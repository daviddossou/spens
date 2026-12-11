# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin user internal flag", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)  { create(:user, :admin) }
  let(:target) { create(:user) }

  before { sign_in admin, scope: :user }

  it "marks a user as internal and logs it" do
    expect { post admin_user_internal_flag_path(user_id: target.id) }
      .to change { target.reload.internal? }.from(false).to(true)

    expect(AdminAuditLog.last).to have_attributes(action: "mark_internal", target_id: target.id)
    expect(response).to redirect_to(admin_user_path(id: target.id))
  end

  it "counts an internal user again once unmarked, and logs it" do
    target.update!(internal: true)

    delete admin_user_internal_flag_path(user_id: target.id)

    expect(target.reload.internal?).to be(false)
    expect(AdminAuditLog.last.action).to eq("unmark_internal")
  end
end
