# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin users", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)  { create(:user, :admin) }
  let(:target) { create(:user) }

  before { sign_in admin, scope: :user }

  it "grants admin and logs it" do
    expect { patch grant_admin_admin_user_path(id: target.id) }
      .to change { target.reload.admin? }.from(false).to(true)
      .and change(AdminAuditLog, :count).by(1)

    expect(AdminAuditLog.last.action).to eq("grant_admin")
  end

  it "revokes admin from another admin" do
    other = create(:user, :admin)

    patch revoke_admin_admin_user_path(id: other.id)
    expect(other.reload.admin?).to be(false)
    expect(AdminAuditLog.last.action).to eq("revoke_admin")
  end

  it "refuses to revoke your own admin" do
    patch revoke_admin_admin_user_path(id: admin.id)
    expect(admin.reload.admin?).to be(true)
  end

  it "marks a user as internal and logs it" do
    expect { patch mark_internal_admin_user_path(id: target.id) }
      .to change { target.reload.internal? }.from(false).to(true)

    expect(AdminAuditLog.last).to have_attributes(action: "mark_internal", target_id: target.id)
    expect(response).to redirect_to(admin_user_path(id: target.id))
  end

  it "counts an internal user again once unmarked, and logs it" do
    target.update!(internal: true)

    patch unmark_internal_admin_user_path(id: target.id)

    expect(target.reload.internal?).to be(false)
    expect(AdminAuditLog.last.action).to eq("unmark_internal")
  end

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
