# frozen_string_literal: true

module Admin
  # Every keyword quick-add uses to tell what kind of movement a sentence is, grouped by kind:
  # the built-in ones from config/quick_entry_keywords.yml (read-only, both languages) and the
  # active learned ones (editable). Income and debt repayments can't be learned: income comes
  # from the category, and a repayment's direction is read from the sentence.
  class KeywordDictionary
    # group => [kind in the built-in YAML, learnable LearnedKeyword kind]
    GROUPS = {
      "income" => [ "income", nil ],
      "transfer" => [ "transfer", "transfer" ],
      "debt_lent" => [ "debt_lent", "debt_out" ],
      "debt_borrowed" => [ "debt_borrowed", "debt_in" ],
      "debt_repaid" => [ "debt_repaid", nil ]
    }.freeze
    LANGS = %w[en fr].freeze

    Group = Struct.new(:key, :kind, :built_in, :learned, keyword_init: true)

    def self.built_in?(phrase)
      normalized = CategoryText.normalize(phrase)
      GROUPS.values.any? { |yaml_kind, _| built_in(yaml_kind).any? { |keyword, _| CategoryText.normalize(keyword) == normalized } }
    end

    # [[keyword, lang], ...]
    def self.built_in(yaml_kind)
      LANGS.flat_map { |lang| Array(QuickEntry::Keywords.kind(lang)[yaml_kind]).map { [ _1, lang ] } }
    end

    def self.built_in_count = GROUPS.values.sum { |yaml_kind, _| built_in(yaml_kind).size }

    def initialize(query: nil)
      @query = CategoryText.normalize(query) if query.present?
    end

    def groups
      learned = LearnedKeyword.global.active.order(:phrase).group_by(&:kind)
      GROUPS.map do |key, (yaml_kind, kind)|
        Group.new(key: key, kind: kind,
                  built_in: self.class.built_in(yaml_kind).select { |keyword, _| matches?(keyword) },
                  learned: Array(learned[kind]).select { matches?(_1.phrase) })
      end
    end

    private

    def matches?(phrase) = @query.nil? || CategoryText.normalize(phrase).include?(@query)
  end
end
