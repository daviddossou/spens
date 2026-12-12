# frozen_string_literal: true

# The reward, right before the home screen: the first time the user sees their money whole,
# with an optional question underneath (Onboarding::QualificationsController saves the answers).
class Onboarding::SummariesController < OnboardingController
  CARDS = %w[question second thanks closed].freeze

  def show
    @accounts = current_space.accounts.active.sort_by { |account| -account.balance }
    @total = @accounts.sum(&:balance)
    @spent = current_space.transactions.joins(:transaction_type).where(transaction_types: { kind: "expense" })
                          .sum(:amount).abs
    @card = qualification_card
    return if turbo_frame_request?

    track_onboarding_step_viewed("summary")
    Analytics.track(current_user, "qualification_viewed") if @card == "question"
  end

  def update
    current_space.update!(onboarding_current_step: "onboarding_completed")
    track_onboarding_step_completed("summary")

    redirect_to consume_return_path || dashboard_path, status: :see_other
  end

  private

  # The question until it is answered or skipped, the second one for those who tried, then thanks.
  def qualification_card
    card = params[:card].presence_in(CARDS)
    return card if card && (card != "second" || current_user.tracking_tried?)

    "question" if current_user.tracking_before.nil?
  end
end
