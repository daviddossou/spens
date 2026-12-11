# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe "activity_events:import_posthog" do
  before(:all) { Rails.application.load_tasks unless Rake::Task.task_defined?("activity_events:import_posthog") }

  it "runs the PostHog import" do
    allow(ActivityEvents::PosthogImport).to receive(:call).and_return(3)

    expect { Rake::Task["activity_events:import_posthog"].execute }.to output(/Imported 3/).to_stdout
  end
end
