# frozen_string_literal: true

module Admin
  # An activity event as a short sentence for the admin, without its subject:
  # "added a transaction with quick-add", "was on the budget". Unknown events fall back to
  # their humanized name.
  module ActivityLabel
    module_function

    MILESTONE = /\Aactivation_(?<name>.+)\z/
    OUTCOMES = %w[kept edited deleted].freeze

    def call(event)
      props = event.properties || {}
      case event.name
      when "page_viewed" then t("page_viewed", page: page(props["page"], props["path"]))
      when "transaction_created" then t(props["source"] == "quick_add" ? "transaction_created_quick_add" : "transaction_created")
      when "quick_entry_resolved" then t("quick_entry_resolved.#{props['outcome'].presence_in(OUTCOMES) || 'other'}")
      when "statement_import_saved" then t("statement_import_saved", count: props["count"].to_i)
      when MILESTONE then t("milestone", milestone: milestone(Regexp.last_match[:name]))
      else known("admin.activity.events.#{event.name}") || event.name.humanize(capitalize: false)
      end
    end

    def t(key, **options)
      I18n.t("admin.activity.events.#{key}", **options)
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
