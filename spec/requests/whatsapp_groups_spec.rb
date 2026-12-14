# frozen_string_literal: true

require "rails_helper"

RSpec.describe "WhatsappGroups", type: :request do
  include Devise::Test::IntegrationHelpers

  before do
    allow(Analytics).to receive(:track)
    allow(Analytics).to receive(:track_anonymous)
  end

  it "sends a signed-in user to the group and counts how they came" do
    user = create(:user)
    sign_in user, scope: :user

    get whatsapp_group_path(locale: nil, via: "button", source: "auto")

    expect(response).to redirect_to(WhatsappInvite::GROUP_URL)
    expect(Analytics).to have_received(:track)
      .with(user, "whatsapp_group_link_opened", hash_including(via: "button", source: "auto", signed_in: true))
  end

  it "counts a scan of the QR code by someone without an account" do
    get whatsapp_group_path(locale: nil, via: "qr")

    expect(response).to redirect_to(WhatsappInvite::GROUP_URL)
    expect(Analytics).to have_received(:track_anonymous)
      .with("whatsapp_group_link_opened", hash_including(via: "qr", signed_in: false))
  end

  it "files an unknown way in as direct" do
    get whatsapp_group_path(locale: nil, via: "<script>")

    expect(Analytics).to have_received(:track_anonymous)
      .with("whatsapp_group_link_opened", hash_including(via: "direct"))
  end

  it "does not count a link preview" do
    get whatsapp_group_path(locale: nil), headers: { "User-Agent" => "WhatsApp/2.23.20.0" }

    expect(response).to redirect_to(WhatsappInvite::GROUP_URL)
    expect(Analytics).not_to have_received(:track_anonymous)
  end
end
