# frozen_string_literal: true

require 'csv'

module ActiveRecord
  module DataClassification
    module Report
      REPORT_COLUNMS = [
        "Server Type",
        "Table",
        "Column",
        "Type",
        "Sensitivity",
        "Clone Handling",
        "Models",
        "Sensitivity Source",
        "Classification",
      ].freeze

      class << self
        def generate
          generate_csv(rows)
        end

        # One Hash per column, keyed by REPORT_COLUNMS, in table and column order: MySQL columns and aggregate
        # JSON paths alike. Tables with no model are included, with every column PENDING_CLASSIFICATION.
        # The same schema and models give the same rows whatever order the models were loaded in.
        def rows
          load_all_models

          found_tables = Set.new
          reflections.flat_map do |reflection|
            fixed_name = fixed_table_name(reflection.table_name)

            if include_table?(reflection.table_name) && found_tables.add?(fixed_name)
              reflection.columns.map { |column| row(reflection, fixed_name, column) }
            else
              []
            end
          end
        end

        private

        def generate_csv(rows)
          CSV.generate(col_sep: "\t", headers: REPORT_COLUNMS) do |csv|
            csv << REPORT_COLUNMS
            rows.each { |row| csv << row.values_at(*REPORT_COLUNMS) }
          end
        end

        def row(reflection, fixed_name, column)
          {
            "Server Type"        => reflection.server_type,
            "Table"              => fixed_name,
            "Column"             => column.column,
            "Type"               => column.type,
            "Sensitivity"        => column.sensitivity,
            "Clone Handling"     => column.anonymization,
            "Models"             => column.models.map(&:name).compact.sort.join(","),
            "Sensitivity Source" => column.sensitivity_source,
            "Classification"     => column.classification,
          }
        end

        # Every table, with a model or without one, ordered by table name.
        def reflections
          modeled     = DataClassification::ModelSpace.models
          table_only  = (DataClassification::TableSpace.all_tables -
                         DataClassification::ModelSpace.all_mysql_model_tables -
                         ActiveRecord::DataClassification.config.ignored_tables).map { |table| ModelReflection.new(table, []) }

          (modeled + table_only).sort_by(&:table_name)
        end

        def include_table?(table_name)
          ActiveRecord::DataClassification.config.excluded_table_patterns.none? { table_name.match?(_1) }
        end

        def fixed_table_name(table_name)
          ActiveRecord::DataClassification.config.table_name_transformer_block.call(table_name)
        end

        def load_all_models
          ActiveRecord::DataClassification.config.load_models_block.call
          ActiveRecord::DataClassification.config.classified_class_names.each do |klass_name, level|
            classify(klass_name.constantize, level)
          end
        end

        def classify(klass, level)
          klass.send(:include, DataClassification::ModelAnnotation)
          klass.data_classification(level)
        end
      end
    end
  end
end
