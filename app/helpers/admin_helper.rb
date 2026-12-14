# frozen_string_literal: true

module AdminHelper
  # The pages that teach the parser: they get the Teaching sidebar instead of the admin one.
  TEACHING_CONTROLLERS = %w[
    admin/corrections admin/learned_aliases admin/learned_keywords
    admin/category_gaps admin/taxonomy_nodes admin/quick_entry_attempts
  ].freeze

  def admin_teaching?
    TEACHING_CONTROLLERS.include?(controller_path)
  end

  # Sidebar groups for the current workspace: [[label, [{ label:, path:, active:, count: }]]].
  def admin_nav_groups
    admin_teaching? ? teaching_nav_groups : monitor_nav_groups
  end

  def monitor_nav_groups
    [
      [ t("admin.nav.monitor"), [
        admin_nav_item(:dashboard, admin_root_path, "admin/dashboard"),
        admin_nav_item(:users, admin_users_path, "admin/users")
      ] ],
      [ t("admin.nav.health"), [
        admin_nav_item(:system, admin_system_path, "admin/system"),
        admin_nav_item(:audit, admin_audit_logs_path, "admin/audit_logs")
      ] ],
      [ t("admin.nav.workspaces"), [
        admin_nav_item(:teaching, admin_corrections_path, nil, count: admin_pending_counts.values.sum)
      ] ]
    ]
  end

  def teaching_nav_groups
    counts = admin_pending_counts
    dictionary = controller_path == "admin/learned_aliases" && params[:state] == "active"
    keyword_dictionary = controller_path == "admin/learned_keywords" && params[:state] == "active"
    [
      [ t("admin.nav.to_review"), [
        admin_nav_item(:corrections, admin_corrections_path, "admin/corrections", count: counts[:corrections]),
        admin_nav_item(:aliases, admin_learned_aliases_path, "admin/learned_aliases",
                       count: counts[:aliases], active: !dictionary),
        admin_nav_item(:keywords, admin_learned_keywords_path, "admin/learned_keywords",
                       count: counts[:keywords], active: !keyword_dictionary),
        admin_nav_item(:gaps, admin_category_gaps_path, "admin/category_gaps")
      ] ],
      [ t("admin.nav.reference"), [
        admin_nav_item(:dictionary, admin_learned_aliases_path(state: "active"), "admin/learned_aliases",
                       active: dictionary),
        admin_nav_item(:keyword_dictionary, admin_learned_keywords_path(state: "active"), "admin/learned_keywords",
                       active: keyword_dictionary),
        admin_nav_item(:taxonomy, admin_taxonomy_nodes_path, "admin/taxonomy_nodes"),
        admin_nav_item(:attempts, admin_quick_entry_attempts_path, "admin/quick_entry_attempts")
      ] ]
    ]
  end

  # `active` narrows a controller match, for two entries sharing one controller.
  def admin_nav_item(key, path, controller, count: nil, active: true)
    { label: t("admin.nav.#{key}"), path: path, count: count,
      active: controller.present? && controller_path == controller && active }
  end

  def admin_pending_counts
    @admin_pending_counts ||= {
      corrections: QuickEntryAttempt.needs_review.count,
      aliases: LearnedAlias.global.candidate.count,
      keywords: LearnedKeyword.global.candidate.count
    }
  end

  # "Awa K.", or the e-mail when there's no name; a visitor when there's no user at all.
  def admin_person_name(user)
    return t("admin.pulse.visitor") if user.nil?

    [ user.first_name, user.last_name.to_s.first.presence&.then { "#{_1}." } ].compact_blank.join(" ").presence || user.email
  end

  # The summary's question, beside the sign-up source: how they tracked before, why they stopped.
  def admin_tracking_before(user)
    return if user.tracking_before.blank?

    before = t("admin.users.tracking_before.#{user.tracking_before}")
    return t("admin.users.tracked_before", answer: before) if user.tracking_stop_reason.blank?

    t("admin.users.tracked_before_stopped", answer: before,
                                            reason: t("admin.users.tracking_stop_reason.#{user.tracking_stop_reason}"))
  end

  # Nothing while the invitation has never been shown.
  def admin_whatsapp_invite(user)
    state = user.whatsapp_invite_state
    return t("admin.users.whatsapp_invite.#{state}") unless state == "pending"
    return if user.whatsapp_invites_shown.zero?

    t("admin.users.whatsapp_invite.pending", count: user.whatsapp_invites_shown, max: WhatsappInvite::MAX_SHOWN)
  end

  def admin_initials(user)
    [ user&.first_name, user&.last_name ].compact_blank.map { _1.first.upcase }.join.presence || "?"
  end

  # Clock time today, date and time before.
  def admin_clock(time)
    time.to_date == Time.current.to_date ? time.strftime("%H:%M") : time.strftime("%d/%m %H:%M")
  end

  # "↑ 2 vs 7" against the past average, with a tone; arrows carry the meaning, not the colour.
  def admin_trend(metric)
    return [ t("admin.pulse.trend.none"), :neutral ] if metric.value.nil? || metric.average.nil?

    diff = (metric.value - metric.average).round(1)
    average = admin_metric_value(metric.average, metric.percent)
    if diff.abs < 1 then [ t("admin.pulse.trend.same", average: average), :neutral ]
    elsif diff.positive? then [ t("admin.pulse.trend.up", diff: admin_metric_value(diff, metric.percent), average: average), :up ]
    else [ t("admin.pulse.trend.down", diff: admin_metric_value(diff.abs, metric.percent), average: average), :down ]
    end
  end

  def admin_metric_value(value, percent = false)
    return "—" if value.nil?

    number = number_with_delimiter(value % 1 == 0 ? value.to_i : value)
    percent ? "#{number} %" : number
  end

  # The PostHog project, for what the admin leaves to PostHog (full funnels, browser errors).
  def admin_posthog_url
    project_id = ENV["POSTHOG_PROJECT_ID"].presence || Rails.application.credentials.dig(:posthog, :project_id)
    "https://us.posthog.com/project/#{project_id}" if project_id.present?
  end

  # Compact timestamp that scans fast on monitor screens: relative under a day, date after.
  def admin_time(time)
    return "—" if time.blank?

    if time > 24.hours.ago
      t("admin.time_ago", time: time_ago_in_words(time))
    else
      time.strftime("%Y-%m-%d %H:%M")
    end
  end

  # Coloured pill for a learned-vocabulary state / attempt outcome / source.
  def admin_badge(text, tone: :neutral)
    tag.span(text, class: "admin-badge admin-badge--#{tone}")
  end

  STATE_TONES = { "candidate" => :warning, "active" => :success, "rejected" => :danger }.freeze
  OUTCOME_TONES = { "pending" => :neutral, "kept" => :success, "edited" => :warning, "deleted" => :danger }.freeze

  def admin_state_badge(state)
    admin_badge(t("admin.states.#{state}", default: state), tone: STATE_TONES.fetch(state.to_s, :neutral))
  end

  def admin_outcome_badge(outcome)
    admin_badge(t("admin.outcomes.#{outcome}", default: outcome), tone: OUTCOME_TONES.fetch(outcome.to_s, :neutral))
  end

  # --- learned vocabulary (works for both LearnedAlias and LearnedKeyword) ---

  def learned_type_label(row)
    row.is_a?(LearnedKeyword) ? t("admin.vocab.keyword") : t("admin.vocab.alias")
  end

  # What the row maps to, in human terms: a category name for an alias, the kind for a keyword.
  def learned_target(row)
    if row.is_a?(LearnedKeyword)
      t("admin.kinds.#{row.kind}", default: row.kind)
    else
      TransactionTaxonomy.name(row.taxonomy_key, I18n.locale)
    end
  end

  # POST approves the row.
  def approve_learned_path(row)
    if row.is_a?(LearnedKeyword)
      admin_learned_keyword_approval_path(learned_keyword_id: row.id)
    else
      admin_learned_alias_approval_path(learned_alias_id: row.id)
    end
  end

  # POST rejects the row; DELETE (with undo_state) restores it.
  def rejection_learned_path(row, undo_state: nil)
    if row.is_a?(LearnedKeyword)
      admin_learned_keyword_rejection_path(learned_keyword_id: row.id, undo_state: undo_state)
    else
      admin_learned_alias_rejection_path(learned_alias_id: row.id, undo_state: undo_state)
    end
  end

  # Taxonomy nodes grouped by kind for category pickers:
  # [["Expense", [["Groceries", "groceries"], ...]], ["Income", [...]]]
  # bilingual: true (admin screens) appends the other language's name so both FR and EN
  # are visible and searchable whatever the admin's locale.
  def taxonomy_grouped_options(bilingual: false)
    TransactionTaxonomy.nodes.group_by { |_key, node| node["kind"] }.map do |kind, nodes|
      [ kind.capitalize, nodes.map { |key, node| [ taxonomy_option_label(node, bilingual), key ] }.sort ]
    end
  end

  def taxonomy_option_label(node, bilingual)
    label = node[I18n.locale.to_s] || node["en"]
    return label unless bilingual

    other = node[I18n.locale.to_s == "fr" ? "en" : "fr"]
    other.present? && other != label ? "#{label} · #{other}" : label
  end

  # --- users ---

  STAGE_TONES = { "onboarding" => :warning, "no_transaction" => :neutral, "activated" => :info, "habit" => :success }.freeze

  def admin_stage_badge(stage)
    admin_badge(t("admin.users.stages.#{stage}"), tone: STAGE_TONES.fetch(stage))
  end

  # "Active now" (with a dot) within the live window, else how long ago.
  def admin_last_active(time)
    return "—" if time.nil?
    return admin_time(time) if time < Admin::Pulse::LivePeople::WINDOW.ago

    safe_join([ tag.span(class: "admin-dot", aria: { hidden: true }), t("admin.users.active_now") ], " ")
  end

  # One cell per day of `window`, filled on the days in `active_days`.
  def admin_activity_strip(window, active_days)
    active = active_days.to_set
    cells = window.map { |day| tag.span(class: class_names("admin-strip__day", "admin-strip__day--on" => active.include?(day))) }
    tag.span(safe_join(cells), class: "admin-strip", role: "img",
                               title: t("admin.users.active_days", count: active.size, days: window.size),
                               aria: { label: t("admin.users.active_days", count: active.size, days: window.size) })
  end

  def admin_day_label(day)
    today = Time.current.to_date
    if day == today then t("admin.users.timeline.today")
    elsif day == today - 1 then t("admin.users.timeline.yesterday")
    else l(day, format: :long)
    end
  end

  def admin_platforms(platforms)
    return "—" if platforms.empty?

    platforms.map { t("admin.pulse.platforms.#{_1}") }.join(" · ")
  end

  # --- teaching ---

  # What the parser understood, without labels: "Expense · Groceries · 1,000 · 2026-08-15".
  def admin_parsed_summary(draft)
    kind = draft["kind"].presence
    kind &&= admin_known_t("admin.kinds.#{kind}") || kind.humanize
    amount = number_with_delimiter(draft["amount"].to_d.to_s("F").delete_suffix(".0")) if draft["amount"].present?
    [ kind, draft["transaction_type_name"], amount, draft["transaction_date"] ].compact_blank.join(" · ").presence || "—"
  end

  # Where a learned phrase came from, in plain words ("User correction", "AI suggestion").
  def admin_source_label(source)
    admin_known_t("admin.vocab.sources.#{source}") || source.to_s.humanize
  end

  def admin_field_label(field)
    admin_known_t("admin.corrections.fields.#{field}") || field.to_s.humanize
  end

  def admin_known_t(key)
    I18n.exists?(key) ? t(key) : nil
  end

  # Human-friendly target for an audit-log row (the record may since have been deleted).
  def admin_audit_target(log)
    case (target = log.target)
    when User then link_to(target.email, admin_user_path(id: target.id))
    when LearnedAlias, LearnedKeyword then tag.code(target.phrase)
    else log.target_type.present? ? "#{log.target_type} ##{log.target_id}" : "—"
    end
  end
end
