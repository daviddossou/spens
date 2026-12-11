# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin user admin role", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)  { create(:user, :admin) }
  let(:target) { create(:user) }

  before { sign_in admin, scope: :user }

  it "grants admin and logs it" do
    expect { post admin_user_admin_role_path(user_id: target.id) }
      .to change { target.reload.admin? }.from(false).to(true)
      .and change(AdminAuditLog, :count).by(1)

    expect(AdminAuditLog.last.action).to eq("grant_admin")
    expect(response).to redirect_to(admin_user_path(id: target.id))
  end

  it "revokes admin from another admin" do
    other = create(:user, :admin)

    delete admin_user_admin_role_path(user_id: other.id)
    expect(other.reload.admin?).to be(false)
    expect(AdminAuditLog.last.action).to eq("revoke_admin")
  end

  it "refuses to revoke your own admin" do
    delete admin_user_admin_role_path(user_id: admin.id)
    expect(admin.reload.admin?).to be(true)
  end

  it "keeps non-admins out" do
    sign_in target, scope: :user

    post admin_user_admin_role_path(user_id: target.id)
    expect(target.reload.admin?).to be(false)
  end
end
