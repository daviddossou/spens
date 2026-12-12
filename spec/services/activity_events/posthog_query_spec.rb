# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActivityEvents::PosthogQuery do
  let(:http) { instance_double(Net::HTTP, :use_ssl= => true, :open_timeout= => 60, :read_timeout= => 60) }

  before { allow(Net::HTTP).to receive(:new).with("us.posthog.com", 443).and_return(http) }

  def response(klass, body)
    klass.new("1.1", klass == Net::HTTPOK ? "200" : "403", "").tap { |r| allow(r).to receive(:body).and_return(body) }
  end

  it "posts the HogQL query to the project with the key and returns its rows" do
    sent = nil
    allow(http).to receive(:request) { |request| sent = request; response(Net::HTTPOK, { results: [ [ 1 ] ] }.to_json) }

    rows = described_class.new(api_key: "phx_key", project_id: "42").rows("SELECT 1")

    expect(rows).to eq([ [ 1 ] ])
    expect(sent.path).to eq("/api/projects/42/query/")
    expect(sent["Authorization"]).to eq("Bearer phx_key")
    expect(JSON.parse(sent.body)).to eq("query" => { "kind" => "HogQLQuery", "query" => "SELECT 1" })
  end

  it "raises when PostHog refuses the query" do
    allow(http).to receive(:request).and_return(response(Net::HTTPForbidden, "{}"))

    expect { described_class.new(api_key: "k", project_id: "42").rows("SELECT 1") }.to raise_error(Net::HTTPError, /403/)
  end

  it "refuses to start without a key" do
    expect { described_class.new(api_key: nil, project_id: "42") }.to raise_error(ArgumentError, /personal API key/)
  end

  it "is configured only with both a key and a project" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("POSTHOG_PERSONAL_API_KEY").and_return("phx_key")
    allow(ENV).to receive(:[]).with("POSTHOG_PROJECT_ID").and_return(nil)

    expect(described_class.configured?).to be(false)

    allow(ENV).to receive(:[]).with("POSTHOG_PROJECT_ID").and_return("42")
    expect(described_class.configured?).to be(true)
  end
end
