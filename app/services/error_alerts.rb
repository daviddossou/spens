# frozen_string_literal: true

# Gates the Solid Errors alert e-mails, which the gem sends for every occurrence: one per
# error and per hour, ten an hour in all, so an error storm or an SMTP outage can't flood
# the inbox or the queue. The errors themselves are always recorded (admin System page).
module ErrorAlerts
  module_function

  HOURLY_CAP = 10

  def deliver(occurrence)
    ErrorAlertJob.perform_later(occurrence) if allowed?(occurrence.error_id)
  end

  def allowed?(error_id)
    hour = Time.current.to_i / 1.hour.to_i
    return false unless count("error_alerts/#{hour}/#{error_id}") == 1

    count("error_alerts/#{hour}/all") <= HOURLY_CAP
  end

  def count(key)
    Rails.cache.increment(key, 1, expires_in: 2.hours).to_i
  end
end
