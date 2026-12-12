# frozen_string_literal: true

require "rails_helper"

RSpec.describe Auth::SessionsController, "sign-out racing a background prefetch", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }
  let(:session_cookie) { "_spens_session" }

  before { sign_in user }

  it "keeps the user signed out when the server handles the prefetch after sign-out" do
    get edit_profile_path
    expect(response).to have_http_status(:ok)
    cookie_sent_by_prefetch = cookies[session_cookie]

    delete destroy_user_session_path

    cookies[session_cookie] = cookie_sent_by_prefetch
    get edit_profile_path, headers: { "Sec-Purpose" => "prefetch" }

    get edit_profile_path
    expect(response).to redirect_to(new_user_session_path)
  end

  it "keeps the user signed out when a late prefetch response restores the old cookie" do
    get edit_profile_path
    cookie_sent_by_prefetch = cookies[session_cookie]

    delete destroy_user_session_path
    cookies[session_cookie] = cookie_sent_by_prefetch

    get edit_profile_path
    expect(response).to redirect_to(new_user_session_path)
  end

  it "leaves the user signed in on their other devices" do
    get edit_profile_path
    other_device_cookie = cookies[session_cookie]

    cookies.delete(session_cookie)
    sign_in user
    get edit_profile_path
    delete destroy_user_session_path

    cookies[session_cookie] = other_device_cookie
    get edit_profile_path
    expect(response).to have_http_status(:ok)
  end

  it "adopts a cookie signed in before sessions were tracked" do
    sign_out user
    login_as(user, scope: :user, run_callbacks: false)
    get edit_profile_path

    get edit_profile_path

    expect(response).to have_http_status(:ok)
    expect(user.user_sessions.count).to eq(1)
  end

  it "signs out a cookie whose session went idle past the cookie lifetime" do
    get edit_profile_path
    user.user_sessions.update_all(last_seen_at: 31.days.ago)

    get edit_profile_path
    expect(response).to redirect_to(new_user_session_path)
  end
end
