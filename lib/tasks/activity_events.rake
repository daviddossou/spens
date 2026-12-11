# frozen_string_literal: true

namespace :activity_events do
  # One-off: copy the PostHog history (server events and signed-in page views) into
  # activity_events, up to when local recording started. Safe to re-run.
  desc "Import the PostHog event history into activity_events"
  task import_posthog: :environment do
    count = ActivityEvents::PosthogImport.call
    puts "Imported #{count} PostHog events into activity_events"
  end
end
