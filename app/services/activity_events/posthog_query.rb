# frozen_string_literal: true

module ActivityEvents
  # Runs a HogQL query on our PostHog project (US region) with a personal API key and returns
  # its rows. Read-only; any failure raises.
  class PosthogQuery
    HOST = "https://us.posthog.com"
    TIMEOUT = 60

    def self.configured?
      setting(:personal_api_key).present? && setting(:project_id).present?
    end

    def self.setting(key)
      ENV["POSTHOG_#{key.to_s.upcase}"].presence || Rails.application.credentials.dig(:posthog, key)
    end

    def initialize(api_key: self.class.setting(:personal_api_key), project_id: self.class.setting(:project_id))
      raise ArgumentError, "PostHog personal API key missing (posthog.personal_api_key)" if api_key.blank?
      raise ArgumentError, "PostHog project id missing (posthog.project_id)" if project_id.blank?

      @api_key = api_key
      @uri = URI("#{HOST}/api/projects/#{project_id}/query/")
    end

    def rows(hogql)
      http = Net::HTTP.new(@uri.host, @uri.port)
      http.use_ssl = true
      http.open_timeout = http.read_timeout = TIMEOUT
      request = Net::HTTP::Post.new(@uri, "Content-Type" => "application/json",
                                          "Authorization" => "Bearer #{@api_key}")
      request.body = { query: { kind: "HogQLQuery", query: hogql } }.to_json
      response = http.request(request)
      raise Net::HTTPError.new("PostHog query #{response.code}: #{response.body.to_s.first(300)}", response) unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body).fetch("results")
    end
  end
end
