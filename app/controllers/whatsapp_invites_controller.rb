# frozen_string_literal: true

# The WhatsApp group invitation, in the bottom sheet. The dashboard opens it on its own when it
# is due (source "auto", counted); the menu opens it on demand, whatever the user answered.
class WhatsappInvitesController < ApplicationController
  before_action :authenticate_user!
  before_action :require_group_url

  def show
    @invite = WhatsappInvite.new(current_user)
    @source = params[:source] == "menu" ? "menu" : "auto"
    @invite.record_shown! if @source == "auto" && @invite.due?

    Analytics.track(current_user, "whatsapp_invite_shown", source: @source, count: current_user.whatsapp_invites_shown)
  end

  def update
    answer = params[:answer].to_s
    return head :unprocessable_entity unless WhatsappInvite::ANSWERS.key?(answer)

    WhatsappInvite.new(current_user).answer!(answer)
    Analytics.track(current_user, "whatsapp_invite_answered", answer: answer, count: current_user.whatsapp_invites_shown)

    # "Join" opens WhatsApp in a new tab: the sheet closes in the browser, nothing to render.
    return head :no_content if answer == "join"

    redirect_to dashboard_path, notice: t(".#{answer}"), status: :see_other
  end

  private

  def require_group_url
    head :not_found unless WhatsappInvite.configured?
  end
end
