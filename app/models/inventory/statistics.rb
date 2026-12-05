# Aggregates for the "Stats" tab, computed by the database in one query.
module Inventory::Statistics
  extend ActiveSupport::Concern

  def statistics
    fields = custom_fields
    selects = [ "COUNT(*) AS items_count" ]
    fields.each do |field|
      column = Item.connection.quote_column_name(field.key)
      case field.type
      when "int"
        selects << "MIN(#{column}) AS #{field.key}_min" << "MAX(#{column}) AS #{field.key}_max" << "AVG(#{column}) AS #{field.key}_avg"
      when "bool"
        selects << "COUNT(*) FILTER (WHERE #{column}) AS #{field.key}_true"
      else
        # mode() is the most frequent value
        selects << "mode() WITHIN GROUP (ORDER BY #{column}) AS #{field.key}_mode"
      end
    end
    items.unscope(:order).select(selects.join(", ")).take.attributes
  end

  # The same aggregates per field, shaped for the external API (see Api::InventoriesController).
  def field_summaries(top: 3)
    stats = statistics
    custom_fields.map do |field|
      summary = { title: field.name, type: field.type, description: field.description.presence }
      summary.merge(
        case field.type
        when "int"
          %w[min max avg].to_h { |name| [ name.to_sym, stats["#{field.key}_#{name}"]&.to_f&.round(2) ] }
        when "bool"
          { true_count: stats["#{field.key}_true"], false_count: stats["items_count"] - stats["#{field.key}_true"] }
        else
          { top_values: items.unscope(:order).where.not(field.key => [ nil, "" ])
                             .group(field.key).order(Arel.sql("COUNT(*) DESC"), field.key => :asc).limit(top).count
                             .map { |value, count| { value:, count: } } }
        end
      )
    end
  end
end
