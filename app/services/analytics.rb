# frozen_string_literal: true

# Thin wrapper around the PostHog client, keeping a local copy of each event in
# activity_events for the admin. No-ops on PostHog when POSTHOG_API_KEY is unset and never
# raises — analytics must not break a user-facing request.
module Analytics
  module_function

  # First-touch attribution copied from users.acquisition onto the PostHog
  # person and the sign-up event, so ad performance reads through to activation.
  ACQUISITION_KEYS = %w[utm_source utm_medium utm_campaign utm_content guide_link landed_at].freeze

  # Per-request (or per-job) context merged into every event: platform (native app vs web),
  # locale and the space, which also becomes the PostHog "space" group. `muted` silences
  # everything (admin impersonation). Reset automatically between requests and jobs.
  class Context < ActiveSupport::CurrentAttributes
    attribute :platform, :locale, :space_id, :muted

    def properties
      { platform: platform, locale: locale, space_id: space_id }.compact
    end
  end

  def track(user, event, properties = {})
    track_at(nil, user, event, properties)
  end

  # Same event, dated `time` instead of now (historical backfills).
  def track_at(time, user, event, properties = {})
    return if Context.muted

    uuid = SecureRandom.uuid
    properties = Context.properties.merge(properties)
    record_locally(uuid, user, event, properties, time)

    attrs = { uuid: uuid, distinct_id: distinct_id(user), event: event, properties: properties }
    attrs[:groups] = { space: Context.space_id } if Context.space_id
    attrs[:timestamp] = time if time
    client&.capture(attrs)
  rescue StandardError => e
    Rails.logger.warn("[Analytics] track failed: #{e.message}")
  end

  # Backfilled event that a re-run must not duplicate: the uuid is derived from `key`, and
  # PostHog collapses events sharing uuid, timestamp, event and person.
  def track_once(key, time, user, event, properties = {})
    uuid = Digest::UUID.uuid_v5(Digest::UUID::OID_NAMESPACE, "#{event}:#{key}")
    properties = properties.merge(backfilled: true)
    record_locally(uuid, user, event, properties, time)
    client&.capture(distinct_id: distinct_id(user), event: event, timestamp: time, uuid: uuid, properties: properties)
  rescue StandardError => e
    Rails.logger.warn("[Analytics] track_once failed: #{e.message}")
  end

  # Local only: PostHog already gets page views from its browser snippet.
  def record_page_view(user, path:, page:)
    return if Context.muted

    record_locally(SecureRandom.uuid, user, "page_viewed", Context.properties.merge(path: path, page: page))
  end

  # Copy in activity_events under the uuid PostHog gets too. A failure is reported, never
  # raised: analytics must not break the request.
  def record_locally(uuid, user, event, properties, time = nil)
    return if user&.destroyed?

    properties = properties.stringify_keys
    ActivityEvent.insert({ id: uuid, user_id: user&.id, name: event, origin: "live",
                           space_id: properties["space_id"], platform: properties["platform"],
                           properties: properties.except("space_id", "platform"),
                           occurred_at: time || Time.current })
  rescue StandardError => e
    Rails.error.report(e, handled: true, context: { activity_event: event })
  end

  def set_person(user, properties)
    client&.identify(distinct_id: distinct_id(user), properties: properties)
  rescue StandardError => e
    Rails.logger.warn("[Analytics] set_person failed: #{e.message}")
  end

  # Server-side event with nobody signed in (a bot check failing at sign-up);
  # no person profile so PostHog does not grow an "anonymous" person.
  def track_anonymous(event, properties = {})
    uuid = SecureRandom.uuid
    record_locally(uuid, nil, event, Context.properties.merge(properties))
    client&.capture(uuid: uuid, distinct_id: "anonymous", event: event,
                    properties: Context.properties.merge(properties, "$process_person_profile" => false))
  rescue StandardError => e
    Rails.logger.warn("[Analytics] track_anonymous failed: #{e.message}")
  end

  # Outcome of a quick-entry parse (kept / edited / deleted), the parser's accuracy signal.
  def track_quick_entry_resolved(attempt)
    Context.set(space_id: attempt.space_id, locale: Context.locale || attempt.locale) do
      track(attempt.user, "quick_entry_resolved",
            outcome: attempt.outcome, source: attempt.source, ai_used: attempt.ai_used?,
            kind: attempt.rules_draft["kind"], category_found: attempt.rules_draft["transaction_type_name"].present?,
            corrected_fields: attempt.corrections&.keys || [])
    end
  end

  def identify(user)
    return if Context.muted

    client&.identify(
      distinct_id: distinct_id(user),
      properties: {
        email: user.email, first_name: user.first_name, created_at: user.created_at&.iso8601,
        **acquisition_properties(user)
      }
    )
  rescue StandardError => e
    Rails.logger.warn("[Analytics] identify failed: #{e.message}")
  end

  def group_identify(space)
    return if Context.muted

    client&.group_identify(
      group_type: "space", group_key: space.id,
      properties: { name: space.name, locale: space.locale, created_at: space.created_at&.iso8601,
                    onboarding_step: space.onboarding_current_step, **onboarding_answers(space) }.compact
    )
  rescue StandardError => e
    Rails.logger.warn("[Analytics] group_identify failed: #{e.message}")
  end

  # What a space answered during onboarding. Nothing free-text, no exact amounts: the
  # income travels as a bracket.
  def onboarding_answers(space)
    {
      financial_goals: space.financial_goals.presence, country: space.country, currency: space.currency,
      income_frequency: space.income_frequency, main_income_source: space.main_income_source,
      savings_rate: space.savings_rate, income_bracket: amount_bracket(space.monthly_income)
    }.compact
  end

  # 1-2-5 bands per decade ("100k-200k", "2k-5k", "1M-2M"): readable in any currency and
  # coarse enough to leave the exact figure in the app.
  def amount_bracket(amount)
    return if amount.nil?

    value = amount.to_d
    return "0" if value <= 0

    decade = 10**Math.log10(value).floor
    low = [ 1, 2, 5 ].reverse.find { |step| value >= step * decade } * decade
    high = { 1 => 2, 2 => 5, 5 => 10 }[low / decade] * decade
    "#{compact_amount(low)}-#{compact_amount(high)}"
  end

  def compact_amount(amount)
    if amount >= 1_000_000_000 then "#{amount / 1_000_000_000}B"
    elsif amount >= 1_000_000 then "#{amount / 1_000_000}M"
    elsif amount >= 1_000 then "#{amount / 1_000}k"
    else amount.to_s
    end
  end

  # The same answers as PostHog person properties, with one boolean per problem
  # ("goal_pay_off_debt") so a cohort or a breakdown needs no array matching.
  def onboarding_person_properties(space)
    chosen = Array(space.financial_goals)
    flags = Space::FINANCIAL_GOALS.to_h { |goal| [ "goal_#{goal}", chosen.include?(goal) ] }
    flags = {} if chosen.empty?

    { onboarding_step: space.onboarding_current_step, **onboarding_answers(space), **flags }
  end

  def acquisition_properties(user)
    user.try(:acquisition)&.slice(*ACQUISITION_KEYS) || {}
  end

  def distinct_id(user)
    "user_#{user.id}"
  end

  def client
    client = Rails.application.config.x.posthog_client
    client.is_a?(PostHog::Client) ? client : nil
  end
end
