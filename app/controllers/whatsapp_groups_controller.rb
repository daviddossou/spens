# frozen_string_literal: true

# spens.me/whatsapp-group: every way into the users' WhatsApp group goes through here, so each
# opening is counted (which button, the QR code or a shared link) before WhatsApp takes over.
class WhatsappGroupsController < ApplicationController
  VIAS = %w[button qr link].freeze
  SOURCES = %w[auto menu].freeze
  # Link-preview fetchers, not readers.
  PREVIEW_BOTS = /bot|crawl|spider|preview|facebookexternalhit|whatsapp|telegram|slack|discord/i

  def show
    track_opening unless request.user_agent.to_s.match?(PREVIEW_BOTS)

    redirect_to WhatsappInvite::GROUP_URL, allow_other_host: true
  end

  private

  def track_opening
    properties = {
      via: VIAS.include?(params[:via]) ? params[:via] : "direct",
      source: SOURCES.include?(params[:source]) ? params[:source] : nil,
      visitor: Digest::SHA256.hexdigest(session.id.to_s)[0, 16]
    }.compact

    if current_user
      Analytics.track(current_user, "whatsapp_group_link_opened", properties.merge(signed_in: true))
    else
      Analytics.track_anonymous("whatsapp_group_link_opened", properties.merge(signed_in: false))
    end
  end
end
