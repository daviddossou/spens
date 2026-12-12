# frozen_string_literal: true

require "rails_helper"

RSpec.describe WhatsappInvite do
  let(:user) { create(:user) }
  let(:now) { Time.zone.local(2026, 12, 12, 10) }
  let(:invite) { described_class.new(user, now: now) }

  before { allow(described_class).to receive(:url).and_return("https://chat.whatsapp.com/spens") }

  describe "#due?" do
    it "is due for someone never asked" do
      expect(invite).to be_due
    end

    it "waits 7 days between two invitations" do
      user.update!(whatsapp_invites_shown: 1, whatsapp_invite_last_shown_at: now - 6.days)
      expect(invite).not_to be_due

      user.update!(whatsapp_invite_last_shown_at: now - 7.days)
      expect(invite).to be_due
    end

    it "stops after 3 invitations, the first one included" do
      user.update!(whatsapp_invites_shown: 3, whatsapp_invite_last_shown_at: now - 30.days)

      expect(invite).not_to be_due
    end

    it "stops for good once answered" do
      %w[joined_via_link already_joined never_ask].each do |state|
        user.update!(whatsapp_invite_state: state)
        expect(invite).not_to be_due
      end
    end

    it "is never due without a group link" do
      allow(described_class).to receive(:url).and_return(nil)

      expect(invite).not_to be_due
    end
  end

  it "counts each automatic invitation" do
    invite.record_shown!

    expect(user.reload).to have_attributes(whatsapp_invites_shown: 1, whatsapp_invite_last_shown_at: now)
  end

  it "stores each answer as the invitation's state" do
    invite.answer!("join")

    expect(user.reload.whatsapp_invite_state).to eq("joined_via_link")
  end
end
