# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin Pulse", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { create(:user, :admin, internal: true) }
  let(:awa) { create(:user, first_name: "Awa", last_name: "Kouassi") }

  before { sign_in admin, scope: :user }

  def live_names = Nokogiri::HTML(response.body).css(".admin-pulse__person .admin-pulse__who").map(&:text)

  it "shows who is here right now and what they did, leaving internal accounts out" do
    create(:activity_event, user: awa, name: "transaction_created", properties: { "source" => "quick_add" },
                            platform: "native", occurred_at: 2.minutes.ago)
    create(:activity_event, user: create(:user, first_name: "Staff", internal: true), occurred_at: 1.minute.ago)

    get admin_root_path

    expect(response).to have_http_status(:success)
    expect(live_names).to eq([ "Awa K." ])
    expect(response.body).to include("added a transaction with quick-add")
  end

  it "includes internal accounts on request" do
    create(:activity_event, user: create(:user, first_name: "Staff", last_name: "", internal: true), occurred_at: 1.minute.ago)

    get admin_root_path(internal: "1")

    expect(live_names).to include("Staff")
  end

  it "filters the activity feed" do
    create(:activity_event, user: awa, name: "user_signed_up", occurred_at: 5.minutes.ago)
    create(:activity_event, user: awa, name: "transaction_deleted", occurred_at: 4.minutes.ago)

    get admin_root_path(feed: "sign_ups")

    feed = Nokogiri::HTML(response.body).css(".admin-feed__row").map { _1.text.squish }
    expect(feed).to contain_exactly(a_string_including("signed up"))
  end
end
