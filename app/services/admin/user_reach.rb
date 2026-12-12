# frozen_string_literal: true

module Admin
  # How Spens can reach a user: the daily reminder, push devices, lifecycle e-mails.
  class UserReach
    Result = Struct.new(:reminder, :reminder_hour, :push_devices, :push_last_used_at,
                        :emails_unsubscribed_at, :last_email_opened_at, keyword_init: true)

    def initialize(user)
      @user = user
    end

    def call
      memberships = @user.memberships.to_a
      enabled = memberships.find(&:reminder_enabled?)
      Result.new(
        reminder: reminder_state(enabled, memberships),
        reminder_hour: enabled&.reminder_hour,
        push_devices: @user.push_subscriptions.count,
        push_last_used_at: @user.push_subscriptions.maximum(:last_used_at),
        emails_unsubscribed_at: @user.lifecycle_emails_unsubscribed_at,
        last_email_opened_at: @user.activity_events.where(name: "lifecycle_email_opened").maximum(:occurred_at)
      )
    end

    private

    # on | declined | off
    def reminder_state(enabled, memberships)
      return "on" if enabled
      return "declined" if memberships.any?(&:reminder_declined_at)

      "off"
    end
  end
end
