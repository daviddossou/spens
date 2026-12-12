# frozen_string_literal: true

require "rails_helper"

RSpec.describe ErrorAlertJob, type: :job do
  let(:error) do
    SolidErrors::Error.create!(exception_class: "NoMethodError", message: "boom", severity: "error",
                               fingerprint: SecureRandom.hex(32))
  end
  let(:occurrence) { SolidErrors::Occurrence.create!(error: error, backtrace: "app/models/user.rb:1:in `boom'") }

  around do |example|
    SolidErrors.email_to = "alerts@example.com"
    example.run
  ensure
    SolidErrors.email_to = nil
  end

  before { ActionMailer::Base.deliveries.clear }

  it "e-mails the alert and counts it" do
    described_class.perform_now(occurrence)

    expect(ActionMailer::Base.deliveries.last.subject).to include("NoMethodError")
    expect(ActivityEvent.where(name: "error_alert_sent").count).to eq(1)
  end

  it "tracks a failed delivery instead of raising it" do
    mailer = Mail::TestMailer.new({})
    allow(mailer).to receive(:deliver!).and_raise(Net::SMTPServerBusy, "421 Service not available")
    allow(Mail::TestMailer).to receive(:new).and_return(mailer)

    expect { described_class.perform_now(occurrence) }.not_to raise_error
    expect(ActivityEvent.find_by(name: "error_alert_failed").properties).to include("failure" => "Net::SMTPServerBusy")
  end
end
