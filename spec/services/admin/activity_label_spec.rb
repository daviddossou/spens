# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::ActivityLabel do
  def label(name, properties = {}) = described_class.call(ActivityEvent.new(name: name, properties: properties))

  it "tells quick-add transactions apart" do
    expect(label("transaction_created", "source" => "quick_add")).to eq("added a transaction with quick-add")
    expect(label("transaction_created", "source" => "manual")).to eq("added a transaction")
  end

  it "says what the person did with a quick-add" do
    expect(label("quick_entry_resolved", "outcome" => "edited")).to eq("corrected a quick-add")
  end

  it "names the page area someone was on, else its path" do
    expect(label("page_viewed", "page" => "budgets#show", "path" => "/budgets/:id")).to eq("was on the budget")
    expect(label("page_viewed", "page" => "onboarding/balances#show")).to eq("was on onboarding")
    expect(label("page_viewed", "page" => "mystery#show", "path" => "/mystery")).to eq("was on /mystery")
  end

  it "names activation milestones and counts saved import lines" do
    expect(label("activation_first_goal")).to eq("reached “first goal”")
    expect(label("statement_import_saved", "count" => 24)).to eq("saved a statement import (24 lines)")
  end

  it "reads the summary question's answers with the profile's words" do
    expect(label("qualification_answered", "question" => 1, "answer" => "notebook"))
      .to eq("said they tracked spending before with: notebook")
    expect(label("qualification_answered", "question" => 2, "answer" => "too_long"))
      .to eq("said they stopped because: too long")
  end

  it "tells an automatic WhatsApp invitation from one opened in the menu" do
    expect(label("whatsapp_invite_shown", "source" => "auto", "count" => 2)).to eq("saw the WhatsApp group invitation (2/3)")
    expect(label("whatsapp_invite_shown", "source" => "menu", "count" => 0)).to eq("opened the WhatsApp group from the menu")
  end

  it "says which answer was given to the WhatsApp invitation" do
    expect(label("whatsapp_invite_answered", "answer" => "never_ask")).to eq("answered “Don't ask me again”")
  end

  it "says how the WhatsApp group link was opened" do
    expect(label("whatsapp_group_link_opened", "via" => "qr")).to eq("opened the WhatsApp group link (QR code)")
    expect(label("whatsapp_group_link_opened", "via" => "?")).to eq("opened the WhatsApp group link (direct)")
  end

  it "falls back to the event's own name" do
    expect(label("reminder_enabled")).to eq("reminder enabled")
  end
end
