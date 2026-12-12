# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin user profile parts" do
  let(:now) { Time.zone.local(2026, 12, 10, 15, 0) }
  let(:user) { create(:user, created_at: 10.days.ago) }
  let(:space) { user.spaces.first }

  around { |example| travel_to(now) { example.run } }

  describe Admin::UserProgress do
    it "dates each step reached, marks onboarding done when its time is unknown, and leaves the rest open" do
      ActivationMilestone.create!(user: user, name: "first_account", created_at: 9.days.ago)

      progress = described_class.new(user).call.to_h

      expect(progress["signed_up"]).to eq(user.created_at)
      expect(progress["onboarded"]).to be(true)
      expect(progress["first_account"]).to eq(9.days.ago)
      expect(progress["first_goal"]).to be_nil
    end
  end

  describe Admin::UserEngagement do
    it "counts active days and how transactions came in, leaving opening balances out" do
      create(:activity_event, user: user, occurred_at: 1.hour.ago)
      create(:activity_event, user: user, occurred_at: 2.days.ago)
      expense = create(:transaction_type, space: space, kind: "expense")
      opening = create(:transaction_type, space: space, kind: "initial_balance")
      quick = create(:transaction, user: user, transaction_type: expense).tap { _1.update_columns(user_id: user.id) }
      create(:quick_entry_attempt, user: user, space: space, created_transaction: quick, outcome: "kept")
      create(:transaction, user: user, transaction_type: expense).update_columns(user_id: user.id)
      create(:transaction, user: user, transaction_type: opening).update_columns(user_id: user.id)

      result = described_class.new(user, now: now).call

      expect(result.active_days.size).to eq(2)
      expect(result.by_source).to eq("quick_add" => 1, "form" => 1, "import" => 0)
      expect([ result.quick_add_kept, result.quick_add_answered ]).to eq([ 1, 1 ])
    end
  end

  describe Admin::UserReach do
    it "reports the reminder, push devices and e-mail subscription" do
      user.memberships.first.update!(reminder_enabled: true, reminder_hour: 7)
      create(:push_subscription, user: user, last_used_at: 1.hour.ago)
      create(:activity_event, user: user, name: "lifecycle_email_opened", occurred_at: 2.days.ago)

      reach = described_class.new(user).call

      expect(reach).to have_attributes(reminder: "on", reminder_hour: 7, push_devices: 1,
                                       emails_unsubscribed_at: nil, last_email_opened_at: 2.days.ago)
    end

    it "tells a declined reminder from one never set" do
      user.memberships.first.update!(reminder_declined_at: 1.day.ago)

      expect(described_class.new(user).call.reminder).to eq("declined")
    end
  end

  describe Admin::UserTimeline do
    it "groups the user's events by day, newest first, without automatic events or admin pages" do
      today = create(:activity_event, user: user, name: "app_opened", occurred_at: 1.hour.ago)
      yesterday = create(:activity_event, user: user, name: "transaction_created", occurred_at: 1.day.ago)
      create(:activity_event, user: user, name: "transactions#create", occurred_at: 1.day.ago)
      create(:activity_event, user: user, name: "page_viewed", properties: { "page" => "admin/users#show" },
                              occurred_at: 1.day.ago)

      expect(described_class.new(user).days).to eq([ [ now.to_date, [ today ] ], [ 1.day.ago.to_date, [ yesterday ] ] ])
    end

    it "filters and pages back in time" do
      stub_const("#{described_class}::PAGE", 2)
      views = 3.times.map { |i| create(:activity_event, user: user, name: "page_viewed", occurred_at: (i + 1).hours.ago) }
      create(:activity_event, user: user, name: "app_opened", occurred_at: 10.minutes.ago)

      first = described_class.new(user, filter: "pages")
      expect(first.days.flat_map(&:last)).to eq(views.first(2))

      second = described_class.new(user, filter: "pages", before: first.earlier_before)
      expect(second.days.flat_map(&:last)).to eq([ views.last ])
      expect(second.earlier_before).to be_nil
    end
  end
end
