# frozen_string_literal: true

require "rails_helper"

RSpec.describe "WhatsappInviteEvents", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user, whatsapp_invites_shown: 2) }

  before do
    sign_in user, scope: :user
    allow(Analytics).to receive(:track)
  end

  it "records the QR code being shown" do
    post whatsapp_invite_events_path, params: { name: "qr_viewed", source: "menu" }

    expect(response).to have_http_status(:no_content)
    expect(Analytics).to have_received(:track).with(user, "whatsapp_invite_qr_viewed", { source: "menu" })
  end

  it "records a close without an answer with the number of invitations shown" do
    post whatsapp_invite_events_path, params: { name: "dismissed", source: "auto" }

    expect(Analytics).to have_received(:track).with(user, "whatsapp_invite_dismissed", { source: "auto", count: 2 })
  end

  it "refuses any other event" do
    post whatsapp_invite_events_path, params: { name: "transaction_deleted" }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(Analytics).not_to have_received(:track)
  end

  it "needs a signed-in user" do
    sign_out :user

    post whatsapp_invite_events_path, params: { name: "qr_viewed" }

    expect(Analytics).not_to have_received(:track)
  end
end
