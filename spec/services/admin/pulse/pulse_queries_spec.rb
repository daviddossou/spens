# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Pulse queries" do
  let(:now) { Time.zone.local(2026, 12, 10, 15, 0) }
  let(:users) { User.external }

  around { |example| travel_to(now) { example.run } }

  def event(user, at, name = "app_opened", **attrs)
    create(:activity_event, user: user, occurred_at: at, name: name, **attrs)
  end

  describe Admin::Pulse::LivePeople do
    it "lists people active in the last 15 minutes with their latest event, newest first, without internal ones" do
      awa = create(:user)
      idriss = create(:user)
      staff = create(:user, internal: true)
      old = create(:user)
      event(awa, 10.minutes.ago, "app_opened")
      event(awa, 2.minutes.ago, "transaction_created")
      event(idriss, 5.minutes.ago)
      event(staff, 1.minute.ago)
      event(old, 20.minutes.ago)

      live = described_class.new(users: users, now: now).call

      expect(live.map(&:user)).to eq([ awa, idriss ])
      expect(live.first.name).to eq("transaction_created")
    end

    it "leaves out people whose only recent events are messages Spens sent them" do
      event(create(:user), 2.minutes.ago, "reminder_sent")

      expect(described_class.new(users: users, now: now).call).to be_empty
    end
  end

  describe Admin::Pulse::Today do
    it "compares today so far with the average of the past days up to the same hour" do
      user = create(:user, created_at: 2.days.ago)
      event(user, now.beginning_of_day + 1.hour)
      event(create(:user, created_at: 3.days.ago), 1.day.ago - 2.hours)
      event(user, 1.day.ago + 2.hours) # later in the day than now: not counted

      metric = described_class.new(users: users, now: now).call.find { _1.key == :active_people }

      expect(metric.value).to eq(1)
      expect(metric.average).to eq((1 / 7.0).round(1))
    end

    it "does not count people whose only events today are messages Spens sent them" do
      user = create(:user, created_at: 2.days.ago)
      %w[reminder_sent lifecycle_email_sent lifecycle_email_opened].each { event(user, 1.hour.ago, _1) }

      metric = described_class.new(users: users, now: now).call.find { _1.key == :active_people }

      expect(metric.value).to eq(0)
    end

    it "counts real transactions only, leaving opening balances out" do
      user = create(:user)
      kinds = { expense: 2, initial_balance: 1 }
      kinds.each do |kind, count|
        type = create(:transaction_type, space: user.spaces.first, kind: kind.to_s)
        count.times { create(:transaction, user: user, transaction_type: type).update_columns(user_id: user.id) }
      end

      metric = described_class.new(users: users, now: now).call.find { _1.key == :transactions }

      expect(metric.value).to eq(2)
    end

    it "gives the kept-as-parsed share of answered quick-adds, and none without any" do
      user = create(:user)
      space = user.spaces.first
      create(:quick_entry_attempt, user: user, space: space, outcome: "kept")
      create(:quick_entry_attempt, user: user, space: space, outcome: "edited")
      create(:quick_entry_attempt, user: user, space: space, outcome: "pending")

      metric = described_class.new(users: users, now: now).call.find { _1.key == :quick_add_kept }

      expect(metric).to have_attributes(value: 50, average: nil, percent: true)
    end
  end

  describe Admin::Pulse::DailyActive do
    it "counts distinct people per day over 30 days, with empty days at zero" do
      user = create(:user)
      2.times { event(user, now - 1.hour) }
      event(create(:user), now - 1.hour)
      event(user, 3.days.ago)

      days = described_class.new(users: users, now: now).call

      expect(days.size).to eq(30)
      expect(days.last).to eq([ now.to_date, 2 ])
      expect(days.to_h[3.days.ago.to_date]).to eq(1)
      expect(days.to_h[2.days.ago.to_date]).to eq(0)
    end

    it "counts a page view as activity but not a message Spens sent" do
      event(create(:user), now - 1.hour, "page_viewed")
      event(create(:user), now - 1.hour, "reminder_sent")

      expect(described_class.new(users: users, now: now).call.last).to eq([ now.to_date, 1 ])
    end
  end

  describe Admin::Pulse::SignupFunnel do
    it "follows the week's sign-ups step by step" do
      done = create(:user, created_at: 2.days.ago)
      ActivationMilestone.create!(user: done, name: "first_account")
      ActivationMilestone.create!(user: done, name: "first_transaction")
      event(done, 1.day.ago)
      fresh = create(:user, :unconfirmed, :onboarding_incomplete, created_at: 1.hour.ago)
      event(fresh, 30.minutes.ago)
      create(:user, created_at: 10.days.ago)

      steps = described_class.new(users: users, now: now).call.to_h

      expect(steps).to eq(signed_up: 2, confirmed: 1, onboarded: 1, first_account: 1,
                          first_transaction: 1, came_back: 1)
    end

    it "does not take a reminder received another day for a return" do
      user = create(:user, created_at: 2.days.ago)
      event(user, 1.day.ago, "reminder_sent")

      expect(described_class.new(users: users, now: now).call.to_h[:came_back]).to eq(0)
    end
  end

  describe Admin::Pulse::FollowUps do
    it "counts people stuck in onboarding, without a transaction, and gone quiet" do
      create(:user, :onboarding_incomplete, created_at: 5.days.ago)
      create(:user, :onboarding_incomplete, created_at: 1.day.ago) # too early to call stuck
      quiet = create(:user, created_at: 60.days.ago, last_active_at: 20.days.ago)
      ActivationMilestone.create!(user: quiet, name: "first_transaction")

      expect(described_class.new(users: users, now: now).call)
        .to eq(stuck_in_onboarding: 1, no_transaction: 2, gone_quiet: 1)
    end
  end

  describe Admin::Pulse::Feed do
    it "shows what people did, without page views, automatic events or messages Spens sent" do
      user = create(:user)
      kept = [ event(user, 1.minute.ago, "transaction_created"), event(nil, 2.minutes.ago, "turnstile_failed", user: nil) ]
      event(user, 1.minute.ago, "page_viewed")
      event(user, 1.minute.ago, "transactions#create")
      event(user, 1.minute.ago, "reminder_sent")
      event(user, 1.minute.ago, "lifecycle_email_opened")

      expect(described_class.new(users: users).call).to eq(kept)
    end

    it "narrows to one kind of activity, activation steps counting as sign-ups" do
      user = create(:user)
      milestone = event(user, 1.minute.ago, "activation_first_account")
      event(user, 2.minutes.ago, "transaction_created")

      expect(described_class.new(users: users, filter: "sign_ups").call).to eq([ milestone ])
      expect(described_class.new(users: users, filter: "nonsense").filter).to be_nil
    end
  end

  describe Admin::Pulse::SystemHealth do
    it "flags new errors, failed imports and more bot-check blocks than sign-ups" do
      SolidErrors::Error.create!(exception_class: "NoMethodError", message: "boom", severity: "error",
                                 fingerprint: SecureRandom.hex(32))
      create(:statement_import, status: "failed")
      2.times { event(nil, 1.hour.ago, "turnstile_failed", user: nil) }

      checks = described_class.new(now: now).call.index_by(&:key)

      expect(checks[:app_errors]).to have_attributes(value: 1, ok: false)
      expect(checks[:failed_imports]).to have_attributes(value: 1, ok: false)
      expect(checks[:bot_check].ok).to be(false)
      expect(checks[:failed_jobs]).to have_attributes(value: nil, ok: true)
    end
  end
end
