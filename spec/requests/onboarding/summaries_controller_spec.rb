# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Onboarding::SummariesController', type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user, onboarding_current_step: 'onboarding_summary', country: 'BJ', currency: 'XOF') }
  let(:space) { user.spaces.first }
  let(:copy) { ->(key, **options) { CGI.escapeHTML(I18n.t("onboarding.summaries.show.#{key}", **options)) } }

  before do
    sign_in user, scope: :user
    create(:account, space: space, name: I18n.t('account_templates.wallet'), balance: 8500)
    create(:account, space: space, name: I18n.t('account_templates.mobile_money'), balance: 12_000)
  end

  it 'shows the total, the accounts biggest first, and the starting-point note' do
    get onboarding_summaries_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include(ApplicationController.helpers.money(20_500, 'XOF'), copy.call(:total_places, count: 2), copy.call(:note), copy.call(:enter))
    expect(response.body.index('Mobile Money')).to be < response.body.index('Wallet')
  end

  describe 'the optional question' do
    let(:question) { CGI.escapeHTML(I18n.t('onboarding.qualification.question_1')) }
    let(:second_question) { CGI.escapeHTML(I18n.t('onboarding.qualification.question_2')) }

    it 'asks how the person tracked spending before, and counts the card as seen' do
      allow(Analytics).to receive(:track)

      get onboarding_summaries_path

      expect(response.body).to include(question, CGI.escapeHTML(I18n.t('onboarding.qualification.answers_1.never_tried')))
      expect(response.body).not_to include(second_question)
      expect(Analytics).to have_received(:track).with(user, 'qualification_viewed')
    end

    it 'opens the second question for someone who already tried, with the total folded' do
      user.update!(tracking_before: 'notebook')

      get onboarding_summaries_path(card: 'second')

      expect(response.body).to include(second_question, 'gather-total--compact')
      expect(response.body).not_to include(copy.call(:note))
    end

    it 'never opens the second question for someone who never tried' do
      user.update!(tracking_before: 'never_tried')

      get onboarding_summaries_path(card: 'second')

      expect(response.body).not_to include(second_question, question)
    end

    it 'thanks once answered' do
      user.update!(tracking_before: 'envelopes')

      get onboarding_summaries_path(card: 'thanks')

      expect(response.body).to include(CGI.escapeHTML(I18n.t('onboarding.qualification.thanks_title')))
    end

    it 'stays away once answered or skipped' do
      user.update!(tracking_before: 'skipped')

      get onboarding_summaries_path

      expect(response.body).not_to include(question)
      expect(response.body).to include(copy.call(:enter))
    end
  end

  it 'completes onboarding and enters the app' do
    allow(Analytics).to receive(:track)

    patch onboarding_summaries_path

    expect(response).to redirect_to(dashboard_path)
    expect(space.reload).to be_onboarding_completed
    expect(Analytics).to have_received(:track).with(user, 'onboarding_step_completed', hash_including(step: 'summary'))
  end
end
