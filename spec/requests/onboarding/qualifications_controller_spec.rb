# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Onboarding::QualificationsController", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user, onboarding_current_step: "onboarding_summary") }

  before do
    sign_in user, scope: :user
    allow(Analytics).to receive(:track)
  end

  def answer(question, value)
    patch onboarding_qualification_path, params: { question: question, answer: value }
  end

  it "saves the first answer and opens the second question for someone who tried" do
    answer(1, "spreadsheet")

    expect(user.reload.tracking_before).to eq("spreadsheet")
    expect(response).to redirect_to(onboarding_summaries_path(card: "second"))
    expect(Analytics).to have_received(:track)
      .with(user, "qualification_answered", hash_including(question: 1, answer: "spreadsheet"))
  end

  it "goes straight to the thanks for envelopes and never tried" do
    answer(1, "envelopes")

    expect(user.reload.tracking_before).to eq("envelopes")
    expect(response).to redirect_to(onboarding_summaries_path(card: "thanks"))
  end

  it "saves why the person stopped, then thanks" do
    user.update!(tracking_before: "notebook")

    answer(2, "forgot")

    expect(user.reload.tracking_stop_reason).to eq("forgot")
    expect(response).to redirect_to(onboarding_summaries_path(card: "thanks"))
  end

  it "drops the stop reason when the first answer changes to one without a stop" do
    user.update!(tracking_before: "notebook", tracking_stop_reason: "too_long")

    answer(1, "never_tried")

    expect(user.reload).to have_attributes(tracking_before: "never_tried", tracking_stop_reason: nil)
  end

  it "records a skip of the first question and closes the card" do
    answer(1, "skipped")

    expect(user.reload.tracking_before).to eq("skipped")
    expect(response).to redirect_to(onboarding_summaries_path(card: "closed"))
    expect(Analytics).to have_received(:track).with(user, "qualification_skipped", question: 1)
  end

  it "keeps the first answer when the second question is skipped" do
    user.update!(tracking_before: "other_app")

    answer(2, "skipped")

    expect(user.reload).to have_attributes(tracking_before: "other_app", tracking_stop_reason: nil)
    expect(Analytics).to have_received(:track).with(user, "qualification_skipped", question: 2)
  end

  it "refuses an answer that is not offered" do
    answer(1, "tarot")

    expect(response).to have_http_status(:unprocessable_entity)
    expect(user.reload.tracking_before).to be_nil
  end
end
