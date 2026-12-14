# frozen_string_literal: true

# What happens inside the invitation sheet without a request of its own (QR code shown, link
# copied, closed without an answer), sent by the browser so it lands in the admin as well.
class WhatsappInviteEventsController < ApplicationController
  NAMES = %w[qr_viewed link_copied dismissed].freeze
  SOURCES = %w[auto menu].freeze

  before_action :authenticate_user!

  def create
    name = params[:name].to_s
    return head :unprocessable_entity unless NAMES.include?(name)

    properties = { source: params[:source].presence_in(SOURCES) || "auto" }
    properties[:count] = current_user.whatsapp_invites_shown if name == "dismissed"
    Analytics.track(current_user, "whatsapp_invite_#{name}", properties)
    head :no_content
  end
end
