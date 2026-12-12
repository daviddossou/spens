# frozen_string_literal: true

require "rails_helper"

RSpec.describe ErrorAlerts do
  include ActiveJob::TestHelper

  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:now) { Time.zone.local(2026, 12, 10, 15, 5) }

  around { |example| travel_to(now) { example.run } }

  before { allow(Rails).to receive(:cache).and_return(cache) }

  def new_error
    SolidErrors::Error.create!(exception_class: "NoMethodError", message: "boom", severity: "error",
                               fingerprint: SecureRandom.hex(32))
  end

  def occurrence(error = new_error)
    SolidErrors::Occurrence.new(error: error, id: 1)
  end

  it "alerts once per error and per hour" do
    error = new_error

    expect { 3.times { described_class.deliver(occurrence(error)) } }
      .to have_enqueued_job(ErrorAlertJob).exactly(1)
  end

  it "alerts again for the same error the next hour" do
    error = new_error
    described_class.deliver(occurrence(error))

    travel 1.hour

    expect { described_class.deliver(occurrence(error)) }.to have_enqueued_job(ErrorAlertJob)
  end

  it "caps the alerts sent in an hour across all errors" do
    expect { (described_class::HOURLY_CAP + 5).times { described_class.deliver(occurrence) } }
      .to have_enqueued_job(ErrorAlertJob).exactly(described_class::HOURLY_CAP)
  end
end
