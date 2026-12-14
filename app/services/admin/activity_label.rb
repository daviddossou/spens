# frozen_string_literal: true

module Admin
  # An activity event as a short sentence for the admin, without its subject:
  # "added a transaction with quick-add", "was on the budget". Unknown events fall back to
  # their humanized name.
  module ActivityLabel
    module_function

    MILESTONE = /\Aactivation_(?<name>.+)\z/
    OUTCOMES = %w[kept edited deleted].freeze
    INVITE_ANSWERS = %w[join already_joined never_ask].freeze
    GROUP_VIAS = %w[button qr link direct].freeze

    def call(event)
      props = event.properties || {}
      case event.name
      when "page_viewed" then t("page_viewed", page: page(props["page"], props["path"]))
      when "transaction_created" then t(props["source"] == "quick_add" ? "transaction_created_quick_add" : "transaction_created")
      when "quick_entry_resolved" then t("quick_entry_resolved.#{props['outcome'].presence_in(OUTCOMES) || 'other'}")
      when "statement_import_saved" then t("statement_import_saved", count: props["count"].to_i)
      when MILESTONE then t("milestone", milestone: milestone(Regexp.last_match[:name]))
      when "qualification_answered" then qualification(props)
      when "whatsapp_invite_shown"
        props["source"] == "menu" ? t("whatsapp_invite_shown.menu") : t("whatsapp_invite_shown.auto", count: props["count"].to_i)
      when "whatsapp_invite_answered" then t("whatsapp_invite_answered.#{props['answer'].presence_in(INVITE_ANSWERS) || 'other'}")
      when "whatsapp_group_link_opened"
        t("whatsapp_group_link_opened", via: t("whatsapp_group_via.#{props['via'].presence_in(GROUP_VIAS) || 'direct'}"))
      else known("admin.activity.events.#{event.name}") || event.name.humanize(capitalize: false)
      end
    end

    def t(key, **options)
      I18n.t("admin.activity.events.#{key}", **options)
    end

    # Answers read with the admin profile's own words ("notebook", "too long").
    def qualification(props)
      if props["question"].to_i == 2
        t("qualification_answered.stopped", reason: known("admin.users.tracking_stop_reason.#{props['answer']}") || props["answer"])
      else
        t("qualification_answered.before", answer: known("admin.users.tracking_before.#{props['answer']}") || props["answer"])
      end
    end

    def milestone(name)
      known("admin.activity.milestones.#{name}") || name.humanize(capitalize: false)
    end

    # The page's area ("budgets#show" → "the budget"), else its path.
    def page(page, path)
      area = page.to_s.split("#").first.to_s.split("/").first
      known("admin.activity.pages.#{area}") || path.presence || "?"
    end

    def known(key)
      I18n.exists?(key) ? I18n.t(key) : nil
    end
  end
end
