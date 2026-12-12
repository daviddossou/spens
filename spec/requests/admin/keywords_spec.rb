# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin keyword dictionary", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { create(:user, :admin) }

  before { sign_in admin, scope: :user }

  it "shows the built-in keywords and the learned ones, counted as active" do
    LearnedKeyword.admin_teach(phrase: "depanne", kind: "debt_out")

    get admin_learned_keywords_path(state: "active")

    page = Nokogiri::HTML(response.body)
    expect(page.css(".admin-chip--built-in").map { _1.text.squish }).to include("virement FR", "transfer EN")
    expect(page.at_css("details.admin-chip").text).to include("depanne")
    active_count = page.at_css("[aria-current=page] strong").text.delete(",").to_i
    expect(active_count).to eq(Admin::KeywordDictionary.built_in_count + 1)
    expect(page.at_css(".admin-sidebar [aria-current=page]").text.squish).to eq(I18n.t("admin.nav.keyword_dictionary"))
  end

  it "adds a keyword, active straight away, and logs it" do
    expect { post admin_learned_keywords_path, params: { phrase: "dépanné", kind: "debt_out" } }
      .to change { LearnedKeyword.global.active.count }.by(1)

    expect(LearnedKeyword.global.active.last).to have_attributes(phrase: "depanne", kind: "debt_out")
    expect(AdminAuditLog.last.action).to eq("create_keyword")
  end

  it "refuses a keyword that is already built in, or one without a learnable kind" do
    expect { post admin_learned_keywords_path, params: { phrase: "Virement", kind: "transfer" } }
      .not_to change(LearnedKeyword, :count)
    expect(flash[:alert]).to eq(I18n.t("admin.keywords.already_built_in", phrase: "Virement"))

    expect { post admin_learned_keywords_path, params: { phrase: "paie", kind: "income" } }
      .not_to change(LearnedKeyword, :count)
  end

  it "moves a learned keyword to another kind" do
    row = LearnedKeyword.admin_teach(phrase: "depanne", kind: "debt_out")

    patch admin_learned_keyword_path(id: row.id), params: { kind: "debt_in" }

    expect(row.reload.kind).to eq("debt_in")
    expect(AdminAuditLog.last.action).to eq("reassign_keyword")
  end
end
