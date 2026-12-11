# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin navigation", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { create(:user, :admin) }

  before { sign_in admin, scope: :user }

  def sidebar = Nokogiri::HTML(response.body).at_css(".admin-sidebar")

  def current_link = sidebar.at_css("[aria-current=page]")&.text&.squish

  it "gives the admin pages the admin sidebar, with the pending teaching work on the Teaching entry" do
    LearnedAlias.teach(phrase: "zoomzoom", taxonomy_key: "moto_taxi", source: "ai")

    get admin_users_path

    expect(current_link).to eq(I18n.t("admin.nav.users"))
    teaching = sidebar.css("a").find { |a| a.text.include?(I18n.t("admin.nav.teaching")) }
    expect(teaching[:href]).to eq(admin_corrections_path)
    expect(teaching.text.squish).to end_with("1")
  end

  it "gives the teaching pages their own sidebar with a way back to the admin" do
    get admin_corrections_path

    expect(sidebar.text).to include(I18n.t("admin.nav.teaching_tagline"))
    expect(sidebar.css("a").map { |a| a[:href] }).to include(admin_root_path, admin_taxonomy_nodes_path)
    expect(sidebar.text).not_to include(I18n.t("admin.nav.users"))
    expect(current_link).to eq(I18n.t("admin.nav.corrections"))
  end

  it "tells the alias candidates and the dictionary apart" do
    get admin_learned_aliases_path
    expect(current_link).to eq(I18n.t("admin.nav.aliases"))

    get admin_learned_aliases_path(state: "active")
    expect(current_link).to eq(I18n.t("admin.nav.dictionary"))
  end

  it "no longer has the spaces and transactions pages" do
    get "/en/admin/spaces"
    expect(response).to have_http_status(:not_found)

    get "/en/admin/transactions"
    expect(response).to have_http_status(:not_found)
  end
end
