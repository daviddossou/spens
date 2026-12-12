# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::KeywordDictionary do
  it "groups the built-in keywords of both languages with the learned active ones" do
    LearnedKeyword.admin_teach(phrase: "depanne", kind: "debt_out")
    LearnedKeyword.teach(phrase: "candidat", kind: "transfer", source: "ai")

    groups = described_class.new.groups.index_by(&:key)

    expect(groups.keys).to eq(%w[income transfer debt_lent debt_borrowed debt_repaid])
    expect(groups["transfer"].built_in).to include([ "transfer", "en" ], [ "virement", "fr" ])
    expect(groups["debt_lent"].learned.map(&:phrase)).to eq([ "depanne" ])
    expect(groups["transfer"].learned).to be_empty
    expect(groups["income"].kind).to be_nil
  end

  it "narrows every group to a search" do
    groups = described_class.new(query: "Virement").groups.index_by(&:key)

    expect(groups["transfer"].built_in.map(&:first)).to all(include("virement"))
    expect(groups["income"].built_in).to be_empty
  end

  it "knows a built-in keyword whatever its case or accents" do
    expect(described_class.built_in?("Virement")).to be(true)
    expect(described_class.built_in?("depanne")).to be(false)
    expect(described_class.built_in_count).to be > 100
  end
end
