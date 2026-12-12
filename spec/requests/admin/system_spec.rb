# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin system health", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { create(:user, :admin) }

  before { sign_in admin, scope: :user }

  it "shows the checks, recent errors, imports and admin actions" do
    error = SolidErrors::Error.create!(exception_class: "NoMethodError", message: "undefined method for nil",
                                       severity: "error", fingerprint: SecureRandom.hex(32))
    SolidErrors::Occurrence.create!(error: error)
    create(:statement_import, status: "failed", error: "Unreadable PDF")
    AdminAuditLog.record_action(admin_user: admin, action: "grant_admin", target: admin)

    get admin_system_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include(I18n.t("admin.system.needs_a_look", count: 2), "NoMethodError",
                                     "Unreadable PDF", I18n.t("admin.actions.grant_admin"))
  end

  it "lists browser errors by cause when PostHog is set up" do
    query = instance_double(ActivityEvents::PosthogQuery, rows: [
      [ 1.hour.ago.utc.iso8601, "TypeError", "Cannot read properties of null", "/fr/dashboard", "person-a", 2 ],
      [ 2.hours.ago.utc.iso8601, "Error", "Script error.", "/guide", "person-b", 5 ]
    ])
    allow(ActivityEvents::PosthogQuery).to receive_messages(configured?: true, new: query)

    get admin_system_path

    expect(response.body).to include(I18n.t("admin.system.browser.title"), "Cannot read properties of null",
                                     I18n.t("admin.system.browser.kinds.external"),
                                     I18n.t("admin.system.checks.browser_errors.status", app: 2))
  end

  it "switches period" do
    get admin_system_path(period: "30d")

    expect(response.body).to include(I18n.t("admin.system.periods.30d"))
  end

  it "is in the admin sidebar and linked from Pulse" do
    get admin_root_path

    sidebar = Nokogiri::HTML(response.body).at_css(".admin-sidebar")
    expect(sidebar.css("a").map { _1[:href] }).to include(admin_system_path)
    expect(response.body).to include(I18n.t("admin.pulse.health.details"))
  end
end
