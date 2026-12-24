# frozen_string_literal: true

module ActiveRecord
  module DataClassification
    module ModelSpace
      class << self
        # One reflection per table that has at least one model, in table order.
        def models
          models_by_table.map do |table, all_models|
            DataClassification::ModelReflection.new(table, all_models)
          end
        end

        def all_mysql_model_tables
          models_by_table.keys
        end

        def reset!
          @models_by_table = nil
        end

        private

        def include_table?(table_name)
          DataClassification::TableSpace.all_tables.include?(table_name)
        end

        def table_for_model(model)
          model.try(:table_name)
        rescue
          # Some rails models raise an error when you call table name on them.  Ignore these.
        end

        # ObjectSpace has no stable order, so the result is sorted by table and, within a table, by model name.
        # An anonymous class has no stable identity, so it is not reported.
        def models_by_table
          @models_by_table ||= begin
            found = Hash.new { |hash, table| hash[table] = [] }
            ObjectSpace.each_object(Class) do |model|
              table_name = table_for_model(model)
              found[table_name] << model if include_table?(table_name) && model.name
            end
            found.sort.to_h.transform_values { |models| models.sort_by(&:name) }
          end
        end
      end
    end
  end
end
