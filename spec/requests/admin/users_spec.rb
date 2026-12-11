# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin users", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)  { create(:user, :admin) }
  let(:target) { create(:user) }

  before { sign_in admin, scope: :user }

  it "shows which users are internal" do
    target.update!(internal: true)

    get admin_user_path(id: target.id)

    expect(response.body).to include(I18n.t("admin.users.internal"), I18n.t("admin.users.unmark_internal"))
  end

  it "filters the user list by email" do
    create(:user, email: "needle@example.com")
    get admin_users_path(q: "needle")
    expect(response.body).to include("needle@example.com")
  end
end
