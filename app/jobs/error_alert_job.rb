# frozen_string_literal: true

class ErrorAlertJob < ApplicationJob
  queue_as :default

  # A failed alert must not be reported as an error: that error would alert in turn and an
  # SMTP outage would loop. The failure is logged and tracked instead (admin System page).
  def perform(occurrence)
    SolidErrors::ErrorMailer.error_occurred(occurrence).deliver_now
    Analytics.track_anonymous("error_alert_sent")
  rescue StandardError => e
    Rails.logger.error("[ErrorAlerts] alert e-mail failed: #{e.class}: #{e.message}")
    Analytics.track_anonymous("error_alert_failed", failure: e.class.name)
  end
end
