# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::SystemChecks do
  let(:now) { Time.zone.local(2026, 12, 10, 15, 0) }

  around { |example| travel_to(now) { example.run } }

  def checks(period = nil) = described_class.new(period: period, now: now).call.index_by(&:key)

  def error!(at: now - 1.hour)
    SolidErrors::Error.create!(exception_class: "NoMethodError", message: "boom", severity: "error",
                               fingerprint: SecureRandom.hex(32), created_at: at).tap do |error|
      SolidErrors::Occurrence.create!(error: error, created_at: at)
    end
  end

  it "flags new errors and failed imports, and counts what Spens sent" do
    error!
    create(:statement_import, status: "failed")
    user = create(:user)
    create(:activity_event, user: user, name: "reminder_sent", properties: { "channel" => "push" }, occurred_at: 1.hour.ago)
    create(:activity_event, user: user, name: "lifecycle_email_opened", occurred_at: 2.hours.ago)

    results = checks

    expect(results[:app_errors]).to have_attributes(ok: false, figures: { new: 1, occurrences: 1 })
    expect(results[:statement_imports]).to have_attributes(ok: false, figures: include(failed: 1, started: 1))
    expect(results[:reminders].figures).to eq(sent: 1, push: 1, email: 0)
    expect(results[:lifecycle_emails].figures).to include(opened: 1)
    expect(results[:background_jobs].figures).to be_nil
  end

  it "widens the window with the period" do
    error!(at: 3.days.ago)

    expect(checks[:app_errors].ok).to be(true)
    expect(checks("7d")[:app_errors].ok).to be(false)
    expect(described_class.new(period: "forever").period).to eq("24h")
  end

  it "reads browser errors from PostHog when it is set up" do
    allow(Admin::BrowserErrors).to receive(:configured?).and_return(true)
    browser_errors = instance_double(Admin::BrowserErrors, available?: true, summary: { app: 3, people: 2, total: 9 })
    allow(Admin::BrowserErrors).to receive(:new).and_return(browser_errors)

    expect(checks[:browser_errors]).to have_attributes(ok: false, figures: { app: 3, people: 2, total: 9 })
  end

  it "leaves browser errors to PostHog's own page when it is not set up" do
    expect(checks[:browser_errors]).to have_attributes(ok: true, figures: nil)
  end

  it "flags error alert e-mails that could not be sent" do
    create(:activity_event, user: nil, name: "error_alert_sent", occurred_at: 2.hours.ago)
    create(:activity_event, user: nil, name: "error_alert_failed", occurred_at: 1.hour.ago)

    expect(checks[:error_alerts]).to have_attributes(ok: false, figures: { failed: 1, sent: 1 })
  end

  it "flags more bot-check blocks than sign-ups" do
    2.times { create(:activity_event, user: nil, name: "turnstile_failed", occurred_at: 1.hour.ago) }

    expect(checks[:bot_check]).to have_attributes(ok: false, figures: { blocked: 2, signed_up: 0 })
  end

  it "lists unresolved errors seen in the period, most recent first, with their count" do
    older = error!(at: now - 5.hours)
    newer = error!(at: now - 1.hour)
    error!(at: now - 2.hours).update!(resolved_at: now)

    expect(described_class.new(now: now).recent_errors.map { _1.first(2) }).to eq([ [ newer, 1 ], [ older, 1 ] ])
  end
end
