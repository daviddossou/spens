# frozen_string_literal: true

module Admin
  module TaxonomyNodes
    # Moves a category one place up or down among its siblings.
    class PositionsController < BaseController
      DIRECTIONS = { "up" => -1, "down" => 1 }.freeze

      # Normalizes the sequence first so imported duplicates (several 0s) can't make the
      # swap a no-op.
      def update
        node = TaxonomyNode.find(params[:taxonomy_node_id])
        step = DIRECTIONS.fetch(params[:direction].to_s, 0)
        siblings = TaxonomyNode.where(kind: node.kind, parent_key: node.parent_key).ordered.to_a
        siblings.each_with_index { |n, i| n.update_column(:position, i) unless n.position == i }
        index = siblings.index { |n| n.id == node.id }
        other = step.nonzero? && index + step >= 0 ? siblings[index + step] : nil
        if other
          node.update_column(:position, index + step)
          other.update_column(:position, index)
          record_admin_action("update_taxonomy_node", target: node, metadata: { key: node.key, moved: step })
        end
        TransactionTaxonomy.reload!
        redirect_to admin_taxonomy_nodes_path(kind: node.kind, q: params[:q].presence, anchor: helpers.dom_id(node))
      end
    end
  end
end
