# frozen_string_literal: true

# The optional question on the summary: how the person tracked spending before Spens and, for
# those who tried, what made them stop. Each tap saves at once and redraws the summary's card.
class Onboarding::QualificationsController < OnboardingController
  def update
    question = params[:question].to_s == "2" ? 2 : 1
    answer = params[:answer].to_s
    return skip(question) if answer == "skipped"
    return head :unprocessable_entity unless answers(question).include?(answer)

    save(question, answer)
    redirect_to onboarding_summaries_path(card: next_card(question)), status: :see_other
  end

  private

  def skip(question)
    current_user.update!(tracking_before: "skipped") if question == 1
    Analytics.track(current_user, "qualification_skipped", question: question)

    redirect_to onboarding_summaries_path(card: "closed"), status: :see_other
  end

  def answers(question)
    question == 1 ? User::TRACKING_BEFORE - [ "skipped" ] : User::TRACKING_STOP_REASONS
  end

  def save(question, answer)
    if question == 1
      current_user.tracking_before = answer
      current_user.tracking_stop_reason = nil unless current_user.tracking_tried?
    else
      current_user.tracking_stop_reason = answer
    end
    current_user.save!

    Analytics.track(current_user, "qualification_answered", question: question, answer: answer,
                    "$set" => current_user.slice(:tracking_before, :tracking_stop_reason))
  end

  def next_card(question)
    question == 1 && current_user.tracking_tried? ? "second" : "thanks"
  end
end
