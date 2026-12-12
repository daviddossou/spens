# frozen_string_literal: true

module Admin
  # Approving, rejecting and restoring a learned-vocabulary row (alias or keyword), shared by
  # the approval and rejection controllers of both. Each writes an audit entry and
  # turbo-replaces the row in place, a rejection with an inline Undo.
  module VocabularyDecision
    extend ActiveSupport::Concern

    included do
      class_attribute :vocabulary_model, :audit_suffix
      before_action :set_record
    end

    class_methods do
      # vocabulary LearnedAlias, audit: "alias"
      def vocabulary(model, audit:)
        self.vocabulary_model = model
        self.audit_suffix = audit
      end
    end

    private

    def set_record
      @record = vocabulary_model.find(params[:"#{vocabulary_model.model_name.param_key}_id"])
    end

    # Applies the reviewer's inline edits (a fixed-up phrase, a retargeted category or kind).
    def approve_record
      @record.assign_attributes(approved_overrides.merge(state: "active"))
      if @record.save
        record_admin_action("approve_#{audit_suffix}", target: @record)
        respond_review
      else
        redirect_back fallback_location: vocabulary_index_path, alert: @record.errors.full_messages.to_sentence
      end
    end

    def reject_record
      previous_state = @record.state
      @record.reject!
      record_admin_action("reject_#{audit_suffix}", target: @record)
      respond_review(undo_state: previous_state)
    end

    # Undo of a rejection: back to the state it was rejected from.
    def restore_record
      @record.update!(state: params[:undo_state].presence_in(%w[candidate active]) || "candidate")
      record_admin_action("restore_#{audit_suffix}", target: @record)
      respond_review
    end

    def approved_overrides
      overrides = {}
      overrides[:phrase] = CategoryText.normalize(params[:phrase]) if params[:phrase].present?

      if @record.is_a?(LearnedAlias) && params[:taxonomy_key].present? && TransactionTaxonomy.exists?(params[:taxonomy_key])
        overrides[:taxonomy_key] = params[:taxonomy_key]
      elsif @record.is_a?(LearnedKeyword) && LearnedKeyword::KINDS.include?(params[:kind])
        overrides[:kind] = params[:kind]
      end

      overrides
    end

    def vocabulary_index_path
      url_for(controller: "/admin/#{vocabulary_model.model_name.route_key}", action: :index, state: params[:state])
    end

    def respond_review(undo_state: nil)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            @record, partial: "admin/shared/learned_row", locals: { row: @record, undo_state: undo_state }
          )
        end
        format.html { redirect_back fallback_location: vocabulary_index_path }
      end
    end
  end
end
