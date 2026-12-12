# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin quick-add attempts", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { create(:user, :admin) }
  let(:user) { create(:user) }

  before { sign_in admin, scope: :user }

  def attempt(text, source:, outcome:)
    create(:quick_entry_attempt, user: user, space: user.spaces.first, text: text, source: source, outcome: outcome)
  end

  it "shows the kept rate by reader and filters by result" do
    attempt("taxi 1500", source: "rules", outcome: "kept")
    attempt("shawarma 3500", source: "ai", outcome: "edited")

    get admin_quick_entry_attempts_path

    page = Nokogiri::HTML(response.body)
    expect(page.at_css(".admin-teaching__accuracy").text.squish).to include("Rules only 100 %", "Rules + AI 0 %")

    get admin_quick_entry_attempts_path(outcome: "edited")

    rows = Nokogiri::HTML(response.body).css("tbody tr").map { _1.text.squish }
    expect(rows).to contain_exactly(a_string_including("shawarma 3500", I18n.t("admin.attempts.review")))
  end

  it "ignores an unknown filter" do
    attempt("taxi 1500", source: "rules", outcome: "kept")

    get admin_quick_entry_attempts_path(outcome: "bogus", source: "bogus")

    expect(Nokogiri::HTML(response.body).css("tbody tr").size).to eq(1)
  end
end
