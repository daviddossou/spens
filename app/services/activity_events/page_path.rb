# frozen_string_literal: true

module ActivityEvents
  # A path reduced to its page: no locale prefix, no query string, every id as ":id"
  # ("/fr/budgets/3f2c…?month=2" → "/budgets/:id"). Same rule as lib/page_timing.js.
  module PagePath
    module_function

    ID = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|\d+/

    def call(path)
      path.to_s.split("?").first.to_s.sub(%r{\A/(en|fr)(?=/|\z)}, "").gsub(ID, ":id").presence || "/"
    end

    # "controller#action" the path routes to, nil when it routes nowhere.
    def page(path)
      route = Rails.application.routes.recognize_path(path.to_s.split("?").first.to_s)
      "#{route[:controller]}##{route[:action]}".encode(Encoding::UTF_8)
    rescue ActionController::RoutingError
      nil
    end
  end
end
