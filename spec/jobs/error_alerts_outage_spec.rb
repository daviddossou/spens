# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Error alert e-mails during an SMTP outage", type: :job do
  include ActiveJob::TestHelper

  let(:cache) { ActiveSupport::Cache::MemoryStore.new }

  around do |example|
    SolidErrors.send_emails = true
    SolidErrors.email_to = "alerts@example.com"
    travel_to(Time.zone.local(2026, 12, 10, 15, 5)) { example.run }
  ensure
    SolidErrors.send_emails = false
    SolidErrors.email_to = nil
  end

  before do
    allow(Rails).to receive(:cache).and_return(cache)
    ActionMailer::Base.deliveries.clear
  end

  def smtp_down!
    mailer = Mail::TestMailer.new({})
    allow(mailer).to receive(:deliver!).and_raise(Net::SMTPServerBusy, "421 Service not available")
    allow(Mail::TestMailer).to receive(:new).and_return(mailer)
  end

  def smtp_back!
    allow(Mail::TestMailer).to receive(:new).and_call_original
  end

  # Solid Queue runs jobs through ActiveJob::Base.execute, whose executor reports a failing
  # job to Rails.error; perform_enqueued_jobs skips it.
  def run_queue(rounds:)
    rounds.times do
      jobs = queue_adapter.enqueued_jobs.dup
      queue_adapter.enqueued_jobs.clear
      jobs.each do |job|
        ActiveJob::Base.execute(job)
      rescue StandardError
        nil
      end
    end
  end

  def report(message)
    Rails.error.report(RuntimeError.new(message), handled: false)
  end

  it "does not feed failed alert deliveries back into new alerts" do
    smtp_down!
    report("Brevo is down")

    run_queue(rounds: 5)

    expect(queue_adapter.enqueued_jobs).to be_empty
    expect(ActivityEvent.where(name: "error_alert_failed").count).to eq(1)
  end

  it "sends no burst of alerts once the SMTP server is back" do
    smtp_down!
    report("Brevo is down")
    run_queue(rounds: 5)

    smtp_back!
    20.times { report("Brevo is down") }
    20.times { |n| report("distinct failure #{n}") }
    run_queue(rounds: 2)

    expect(ActionMailer::Base.deliveries.size).to be <= ErrorAlerts::HOURLY_CAP
  end
end
