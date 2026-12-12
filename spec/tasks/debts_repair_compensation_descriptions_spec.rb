# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe "debts:repair_compensation_descriptions" do
  before(:all) { Rails.application.load_tasks unless Rake::Task.task_defined?("debts:repair_compensation_descriptions") }

  let(:user) { create(:user) }
  let(:space) { user.spaces.first }
  let(:debt) { create(:debt, space: space, name: "Awa", direction: "lent", total_lent: 10_000) }
  let(:type) { create(:transaction_type, space: space, kind: "compensation", name: "Compensation") }

  def run_task
    Rake::Task["debts:repair_compensation_descriptions"].reenable
    expect { Rake::Task["debts:repair_compensation_descriptions"].invoke }.to output.to_stdout
  end

  def offset(description)
    create(:transaction, space: space, debt: debt, transaction_type: type, description: description)
  end

  it "rewrites the broken description in the locale it was written in, once" do
    french = offset("Translation missing: fr.debts.transaction_description.compensation.lent")
    english = offset("Translation missing: en.debts.transaction_description.compensation.lent")

    run_task
    run_task

    expect(french.reload.description).to eq("Compensation avec Awa")
    expect(english.reload.description).to eq("Offset with Awa")
  end

  it "leaves other descriptions alone" do
    named = offset("Netting with Awa")

    expect { run_task }.not_to(change { named.reload.description })
  end
end
