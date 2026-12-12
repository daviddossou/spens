# frozen_string_literal: true

module Admin
  # The drag-and-drop order of one group of sibling categories: positions follow the received
  # key order. Mixed groups are refused: every key must share the same kind and parent.
  class TaxonomyOrdersController < BaseController
    def update
      nodes = TaxonomyNode.where(key: Array(params[:keys])).to_a
      return head :unprocessable_entity if nodes.empty? ||
                                           nodes.map { |n| [ n.kind, n.parent_key ] }.uniq.size > 1

      by_key = nodes.index_by(&:key)
      Array(params[:keys]).each_with_index { |key, i| by_key[key]&.update_column(:position, i) }
      TransactionTaxonomy.reload!
      record_admin_action("update_taxonomy_node", metadata: { reordered: nodes.size, parent: nodes.first.parent_key })
      head :ok
    end
  end
end
