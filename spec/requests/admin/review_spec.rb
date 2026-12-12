# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin vocabulary review", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActionView::RecordIdentifier

  let(:admin) { create(:user, :admin) }
  before { sign_in admin, scope: :user }

  it "approves a candidate alias and writes an audit row" do
    row = LearnedAlias.teach(phrase: "zoomzoom", taxonomy_key: "moto_taxi", source: "ai")

    expect { post admin_learned_alias_approval_path(learned_alias_id: row.id) }
      .to change { row.reload.state }.from("candidate").to("active")
      .and change(AdminAuditLog, :count).by(1)

    expect(AdminAuditLog.last).to have_attributes(action: "approve_alias", admin_user_id: admin.id, target_id: row.id)
  end

  it "rejects a candidate keyword and writes an audit row" do
    row = LearnedKeyword.teach(phrase: "depanne", kind: "debt_out", source: "ai")

    expect { post admin_learned_keyword_rejection_path(learned_keyword_id: row.id) }
      .to change { row.reload.state }.to("rejected")
      .and change(AdminAuditLog, :count).by(1)

    expect(AdminAuditLog.last.action).to eq("reject_keyword")
  end

  it "approves with inline edits (fixed phrase + retargeted category)" do
    row = LearnedAlias.teach(phrase: "blipblop", taxonomy_key: "moto_taxi", source: "ai")

    post admin_learned_alias_approval_path(learned_alias_id: row.id),
          params: { phrase: "zoomzoom", taxonomy_key: "home_repairs" }

    expect(row.reload).to have_attributes(state: "active", phrase: "zoomzoom", taxonomy_key: "home_repairs")
  end

  it "approves a keyword with an edited kind" do
    row = LearnedKeyword.teach(phrase: "depanne", kind: "debt_in", source: "ai")

    post admin_learned_keyword_approval_path(learned_keyword_id: row.id), params: { kind: "debt_out" }

    expect(row.reload).to have_attributes(state: "active", kind: "debt_out")
  end

  it "approving makes an alias visible to the rules (active_index)" do
    row = LearnedAlias.teach(phrase: "zoomzoom", taxonomy_key: "moto_taxi", source: "ai")

    expect { post admin_learned_alias_approval_path(learned_alias_id: row.id) }
      .to change { LearnedAlias.active_index }.from({}).to("zoomzoom" => "moto_taxi")
  end

  describe "alias dictionary (active tab)" do
    it "renders active aliases grouped by category" do
      LearnedAlias.admin_teach(phrase: "zoomzoom", taxonomy_key: "moto_taxi")
      get admin_learned_aliases_path(state: "active")
      expect(response.body).to include("zoomzoom")
      expect(response.body).to include(TransactionTaxonomy.name("moto_taxi"))
    end

    it "adds an alias straight to active and audits it" do
      expect do
        post admin_learned_aliases_path, params: { phrase: "chez tantie", taxonomy_key: "street_food" }
      end.to change(LearnedAlias.active, :count).by(1).and change(AdminAuditLog, :count).by(1)
      expect(AdminAuditLog.last.action).to eq("create_alias")
    end

    it "rejects an invalid category on create" do
      expect do
        post admin_learned_aliases_path, params: { phrase: "x", taxonomy_key: "nope" }
      end.not_to change(LearnedAlias, :count)
    end

    it "reassigns an alias to another category" do
      row = LearnedAlias.admin_teach(phrase: "zoomzoom", taxonomy_key: "moto_taxi")
      expect do
        patch admin_learned_alias_path(id: row.id), params: { taxonomy_key: "fuel" }
      end.to change { row.reload.taxonomy_key }.from("moto_taxi").to("fuel")
      expect(AdminAuditLog.last.action).to eq("reassign_alias")
    end
  end

  it "restores a just-rejected alias to the state it was rejected from" do
    row = LearnedAlias.teach(phrase: "zoomzoom", taxonomy_key: "moto_taxi", source: "ai")
    post admin_learned_alias_rejection_path(learned_alias_id: row.id)

    expect { delete admin_learned_alias_rejection_path(learned_alias_id: row.id, undo_state: "candidate") }
      .to change { row.reload.state }.from("rejected").to("candidate")
    expect(AdminAuditLog.last.action).to eq("restore_alias")
  end

  it "replaces the row over turbo_stream" do
    row = LearnedKeyword.teach(phrase: "depanne", kind: "debt_out", source: "ai")

    post admin_learned_keyword_approval_path(learned_keyword_id: row.id), headers: { "Accept" => "text/vnd.turbo-stream.html" }

    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include("turbo-stream")
    expect(response.body).to include(dom_id(row))
  end
end
