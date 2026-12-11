# frozen_string_literal: true

FactoryBot.define do
  factory :activity_event do
    id { SecureRandom.uuid }
    user
    name { "transaction_created" }
    occurred_at { Time.current }
  end
end
