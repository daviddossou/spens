# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin users", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)  { create(:user, :admin, internal: true) }
  let(:target) { create(:user, first_name: "Awa", last_name: "Kouassi") }

  before { sign_in admin, scope: :user }

  def names = Nokogiri::HTML(response.body).css("tbody .admin-pulse__who").map(&:text)

  describe "the list" do
    it "shows real users with where they are, leaving internal accounts to their own filter" do
      target
      create(:user, first_name: "Staff", last_name: "", internal: true)

      get admin_users_path

      expect(names).to eq([ "Awa K." ])
      expect(response.body).to include(I18n.t("admin.users.stages.no_transaction"))

      get admin_users_path(filter: "internal")
      expect(names).to contain_exactly("Staff", "John D.")
    end

    it "searches by name or e-mail" do
      target
      create(:user, first_name: "Idriss", email: "needle@example.com")

      get admin_users_path(q: "kouassi")
      expect(names).to eq([ "Awa K." ])

      get admin_users_path(q: "needle")
      expect(response.body).to include("needle@example.com")
    end

    it "is where Pulse's follow-ups lead" do
      get admin_root_path

      expect(response.body).to include(admin_users_path(filter: "gone_quiet"))
    end
  end

  describe "a profile" do
    it "shows progress, reach and the timeline, never amounts or descriptions" do
      create(:transaction, user: target, description: "Secret lunch", amount: 98_765)
      create(:activity_event, user: target, name: "transaction_created", properties: { "source" => "quick_add" },
                              occurred_at: 1.hour.ago)

      get admin_user_path(id: target.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(I18n.t("admin.users.progress.title"), I18n.t("admin.users.reach.title"),
                                       "added a transaction with quick-add")
      expect(response.body).not_to include("Secret lunch", "98765", "98 765")
    end

    it "shows how the person tracked before Spens next to where they came from" do
      target.update!(tracking_before: "notebook", tracking_stop_reason: "too_long")

      get admin_user_path(id: target.id)

      expect(response.body).to include(CGI.escapeHTML(I18n.t("admin.users.tracked_before_stopped",
        answer: I18n.t("admin.users.tracking_before.notebook"),
        reason: I18n.t("admin.users.tracking_stop_reason.too_long"))))
    end

    it "shows where the person stands with the WhatsApp group" do
      target.update!(whatsapp_invites_shown: 2, whatsapp_invite_last_shown_at: 1.day.ago)
      get admin_user_path(id: target.id)
      expect(response.body).to include(I18n.t("admin.users.whatsapp_invite.pending", count: 2, max: 3))

      target.update!(whatsapp_invite_state: "joined_via_link")
      get admin_user_path(id: target.id)
      expect(response.body).to include(I18n.t("admin.users.whatsapp_invite.joined_via_link"))
    end

    it "says nothing about WhatsApp before the first invitation" do
      get admin_user_path(id: target.id)

      expect(response.body).not_to include("WhatsApp:")
    end

    it "shows which users are internal" do
      target.update!(internal: true)

      get admin_user_path(id: target.id)

      expect(response.body).to include(I18n.t("admin.users.internal"), I18n.t("admin.users.unmark_internal"))
    end
  end
end
