# frozen_string_literal: true

module Admin
  # CRUD over the category tree (taxonomy_nodes). Keys are immutable; nodes referenced by
  # transaction_types can only be deactivated, never destroyed. The index is a collapsible
  # tree with search; a row renames inline (edit and show answer with a Turbo Stream row
  # swap). Activation, position and drag-and-drop order live in their own controllers.
  class TaxonomyNodesController < BaseController
    before_action :set_node, only: %i[show edit update destroy]

    def index
      @kind = TransactionTaxonomy::KINDS.include?(params[:kind]) ? params[:kind] : "expense"
      @q = params[:q].to_s.strip
      @parents = TaxonomyNode.parents.where(kind: @kind).ordered.to_a
      @children = TaxonomyNode.where(kind: @kind).where.not(parent_key: nil).ordered.group_by(&:parent_key)
      @reference_counts = TransactionType.where(template_key: TaxonomyNode.select(:key)).group(:template_key).count
      @alias_counts = LearnedAlias.global.active.group(:taxonomy_key).count
      @tree_count = TaxonomyNode.where(active: true).count
      @gap_count = CategoryGapReport.build.size

      if @q.present?
        matches = ->(n) { [ n.name_en, n.name_fr, n.key ].any? { |v| CategoryText.normalize(v).include?(CategoryText.normalize(@q)) } }
        @parents = @parents.select { |p| matches.call(p) || (@children[p.key] || []).any?(&matches) }
        @open_keys = @parents.map(&:key)
      else
        @open_keys = []
      end
    end

    # The row itself, swapped back in when an inline rename is cancelled.
    def show
      render_row_replace
    end

    def new
      @node = TaxonomyNode.new(kind: params[:kind].presence_in(TransactionTaxonomy::KINDS) || "expense",
                               parent_key: params[:parent_key].presence,
                               name_en: params[:name_en].presence,
                               name_fr: params[:name_fr].presence)
    end

    def create
      @node = TaxonomyNode.new(create_params)
      @node.position = next_position(@node)
      if @node.save
        record_admin_action("create_taxonomy_node", target: @node, metadata: { key: @node.key })
        redirect_to(params[:from] == "gaps" ? admin_category_gaps_path : admin_taxonomy_nodes_path(kind: @node.kind),
                    notice: t("admin.taxonomy.created"))
      else
        render :new, status: :unprocessable_entity
      end
    end

    # The full edit page, or the inline rename form swapped in for the row.
    def edit
      respond_to do |format|
        format.html
        format.turbo_stream { render_row_replace(partial: "node_row_form") }
      end
    end

    def update
      if @node.update(update_params)
        record_admin_action("update_taxonomy_node", target: @node, metadata: { key: @node.key })
        respond_to do |format|
          format.turbo_stream { render_row_replace }
          format.html { redirect_to admin_taxonomy_nodes_path(kind: @node.kind), notice: t("admin.taxonomy.updated") }
        end
      else
        respond_to do |format|
          format.turbo_stream { render_row_replace(partial: "node_row_form") }
          format.html { render :edit, status: :unprocessable_entity }
        end
      end
    end

    def destroy
      if @node.destroy
        record_admin_action("destroy_taxonomy_node", target: nil, metadata: { key: @node.key })
        redirect_to admin_taxonomy_nodes_path(kind: @node.kind), notice: t("admin.taxonomy.destroyed")
      else
        redirect_to admin_taxonomy_nodes_path(kind: @node.kind), alert: @node.errors.full_messages.to_sentence
      end
    end

    private

    def set_node
      @node = TaxonomyNode.find(params[:id])
    end

    def render_row_replace(partial: "node_row")
      render turbo_stream: turbo_stream.replace(@node, partial: "admin/taxonomy_nodes/#{partial}", locals: row_locals(@node))
    end

    def row_locals(node)
      siblings = TaxonomyNode.where(kind: node.kind, parent_key: node.parent_key).ordered.pluck(:id)
      {
        node: node,
        first: siblings.first == node.id,
        last: siblings.last == node.id,
        reference_count: TransactionType.where(template_key: node.key).count,
        alias_count: LearnedAlias.global.active.where(taxonomy_key: node.key).count
      }
    end

    def create_params
      params.require(:taxonomy_node).permit(:key, :kind, :parent_key, :name_en, :name_fr)
    end

    def update_params
      params.require(:taxonomy_node).permit(:parent_key, :name_en, :name_fr, :position)
    end

    def next_position(node)
      TaxonomyNode.where(kind: node.kind, parent_key: node.parent_key).maximum(:position).to_i + 1
    end
  end
end
