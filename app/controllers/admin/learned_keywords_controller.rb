# frozen_string_literal: true

module Admin
  # Candidate and rejected keywords keep the review queue (Reviewable). The active tier is the
  # keyword dictionary: built-in keywords (read-only) and learned ones, grouped by kind.
  class LearnedKeywordsController < BaseController
    include Reviewable

    def index
      @state = params[:state].presence_in(Reviewable::STATES) || "candidate"
      return super unless @state == "active"

      @state_counts = reviewable_state_counts
      @dictionary = KeywordDictionary.new(query: params[:q])
      render "admin/learned_keywords/dictionary"
    end

    # Add a keyword straight into the dictionary (active immediately).
    def create
      phrase = params[:phrase].to_s.strip
      return back_to_dictionary(alert: t("admin.keywords.invalid")) unless LearnedKeyword::KINDS.include?(params[:kind])
      return back_to_dictionary(alert: t("admin.keywords.already_built_in", phrase: phrase)) if KeywordDictionary.built_in?(phrase)

      row = LearnedKeyword.admin_teach(phrase: phrase, kind: params[:kind])
      return back_to_dictionary(alert: t("admin.keywords.invalid")) unless row

      record_admin_action("create_keyword", target: row)
      back_to_dictionary(notice: t("admin.keywords.added", phrase: row.phrase))
    end

    # Move a learned keyword to another kind.
    def update
      row = LearnedKeyword.find(params[:id])
      return back_to_dictionary(alert: t("admin.keywords.invalid")) unless LearnedKeyword::KINDS.include?(params[:kind])

      row.update!(kind: params[:kind])
      record_admin_action("reassign_keyword", target: row)
      back_to_dictionary(notice: t("admin.keywords.moved", phrase: row.phrase, kind: t("admin.kinds.#{row.kind}")))
    end

    private

    def reviewable_model = LearnedKeyword

    # Built-in keywords count as active too.
    def reviewable_state_counts
      counts = super
      counts.merge("active" => counts["active"].to_i + KeywordDictionary.built_in_count)
    end

    def back_to_dictionary(**flash)
      redirect_back fallback_location: admin_learned_keywords_path(state: "active"), **flash
    end
  end
end
