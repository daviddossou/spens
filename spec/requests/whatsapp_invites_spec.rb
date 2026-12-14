# frozen_string_literal: true

require "rails_helper"

RSpec.describe "WhatsappInvites", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }
  before do
    sign_in user, scope: :user
    allow(Analytics).to receive(:track)
  end

  describe "GET /whatsapp_invite" do
    it "shows the invitation with the tracked link, the QR and both exits, and counts it" do
      get whatsapp_invite_path(source: "auto")

      expect(response).to have_http_status(:success)
      expect(response.body).to include(CGI.escapeHTML(whatsapp_group_url(locale: nil, via: "button", source: "auto")),
                                       "<svg", CGI.escapeHTML(I18n.t("whatsapp_invites.show.already_joined")),
                                       CGI.escapeHTML(I18n.t("whatsapp_invites.show.never_ask")))
      expect(user.reload.whatsapp_invites_shown).to eq(1)
      expect(Analytics).to have_received(:track).with(user, "whatsapp_invite_shown", source: "auto", count: 1)
    end

    it "does not count an automatic opening that is not due" do
      user.update!(whatsapp_invites_shown: 1, whatsapp_invite_last_shown_at: 1.day.ago)

      get whatsapp_invite_path(source: "auto")

      expect(user.reload.whatsapp_invites_shown).to eq(1)
    end

    it "opens from the menu on demand, without the exits and without counting, even after never ask" do
      user.update!(whatsapp_invite_state: "never_ask")

      get whatsapp_invite_path(source: "menu")

      expect(response).to have_http_status(:success)
      expect(response.body).to include(CGI.escapeHTML(whatsapp_group_url(locale: nil, via: "button", source: "menu")))
      expect(response.body).not_to include(CGI.escapeHTML(I18n.t("whatsapp_invites.show.never_ask")))
      expect(user.reload.whatsapp_invites_shown).to eq(0)
      expect(Analytics).to have_received(:track).with(user, "whatsapp_invite_shown", source: "menu", count: 0)
    end

    it "never shows the WhatsApp address itself, only the Spens redirect" do
      get whatsapp_invite_path(source: "auto")

      expect(response.body).not_to include("chat.whatsapp.com")
      expect(response.body).to include(CGI.escapeHTML(whatsapp_group_url(locale: nil, via: "link")))
    end
  end

  describe "PATCH /whatsapp_invite" do
    it "records a join from the link without rendering anything" do
      patch whatsapp_invite_path, params: { answer: "join" }

      expect(response).to have_http_status(:no_content)
      expect(user.reload.whatsapp_invite_state).to eq("joined_via_link")
      expect(Analytics).to have_received(:track).with(user, "whatsapp_invite_answered", answer: "join", count: 0)
    end

    it "thanks someone who already joined, on the dashboard" do
      patch whatsapp_invite_path, params: { answer: "already_joined" }

      expect(response).to redirect_to(dashboard_path)
      expect(flash[:notice]).to eq(I18n.t("whatsapp_invites.update.already_joined"))
      expect(user.reload.whatsapp_invite_state).to eq("already_joined")
    end

    it "stops asking and says where the group stays" do
      patch whatsapp_invite_path, params: { answer: "never_ask" }

      expect(flash[:notice]).to eq(I18n.t("whatsapp_invites.update.never_ask"))
      expect(user.reload.whatsapp_invite_state).to eq("never_ask")
    end

    it "refuses an unknown answer" do
      patch whatsapp_invite_path, params: { answer: "maybe" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(user.reload.whatsapp_invite_state).to eq("pending")
    end
  end
end
