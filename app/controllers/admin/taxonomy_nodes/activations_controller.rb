# frozen_string_literal: true

module Admin
  module TaxonomyNodes
    # Switching a category on (create) or off (destroy). Protected keys and parents with
    # active children can't be switched off.
    class ActivationsController < BaseController
      before_action :set_node

      def create
        @node.update!(active: true)
        record_admin_action("activate_taxonomy_node", target: @node, metadata: { key: @node.key })
        back_to_tree(notice: t("admin.taxonomy.activated"))
      end

      def destroy
        if @node.protected_key?
          back_to_tree(alert: t("admin.taxonomy.protected"))
        elsif @node.parent? && @node.children.active.exists?
          back_to_tree(alert: t("admin.taxonomy.has_active_children"))
        else
          @node.update!(active: false)
          record_admin_action("deactivate_taxonomy_node", target: @node, metadata: { key: @node.key })
          back_to_tree(notice: t("admin.taxonomy.deactivated"))
        end
      end

      private

      def set_node
        @node = TaxonomyNode.find(params[:taxonomy_node_id])
      end

      def back_to_tree(**flash)
        redirect_to admin_taxonomy_nodes_path(kind: @node.kind), **flash
      end
    end
  end
end
