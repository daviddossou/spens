# frozen_string_literal: true

# The invitation to the Spens users' WhatsApp group: when it may open on its own and what each
# answer does. Its state lives on the user, so a new phone never asks an answered question again.
class WhatsappInvite
  MAX_SHOWN = 3
  INTERVAL = 7.days
  ANSWERS = { "join" => "joined_via_link", "already_joined" => "already_joined", "never_ask" => "never_ask" }.freeze

  def self.url
    ENV["WHATSAPP_GROUP_URL"].presence || Rails.application.credentials.dig(:whatsapp, :group_url)
  end

  def self.configured?
    url.present?
  end

  def initialize(user, now: Time.current)
    @user = user
    @now = now
  end

  # Unanswered, shown fewer than MAX_SHOWN times, the last time at least INTERVAL ago.
  def due?
    return false unless self.class.configured?
    return false unless @user.whatsapp_invite_state == "pending" && @user.whatsapp_invites_shown < MAX_SHOWN

    last = @user.whatsapp_invite_last_shown_at
    last.nil? || last <= @now - INTERVAL
  end

  def record_shown!
    @user.update!(whatsapp_invites_shown: @user.whatsapp_invites_shown + 1, whatsapp_invite_last_shown_at: @now)
  end

  def answer!(answer)
    @user.update!(whatsapp_invite_state: ANSWERS.fetch(answer))
  end
end
