# frozen_string_literal: true

module ErrorAlerts
  # Prepended to SolidErrors::Occurrence (config/initializers/solid_errors.rb).
  module OccurrenceEmail
    private

    def send_email
      ErrorAlerts.deliver(self)
    end
  end
end
