# frozen_string_literal: true

module ActiveRecord
  module DataClassification
    # Classifies the columns of one table, from the models that share it. A table may have no model at all (a join
    # table, a framework table, a table owned by another service): it is then reflected as a table-only entry whose
    # columns have no tag, no structural role and no class default, so they are all PENDING_CLASSIFICATION.
    #
    # Every column gets its id from the first of these that applies:
    #   1. its field-level data_classification: tag
    #   2. its structural role (primary key, belongs_to foreign key, polymorphic type, STI type, created_at,
    #      updated_at, lock_version), through config.field_classification_defaults
    #   3. the class default
    #   4. PENDING_CLASSIFICATION
    class ModelReflection
      attr_reader :server_type, :table_name, :model_name

      def initialize(table_name, models)
        @table_name = table_name
        @models     = sort_models(models)
        @model      = @models.first

        @server_type = find_server_type(table_name)
        @model_name  = @model&.name

        assert_one_class_default
      end

      def columns
        roles = structural_roles

        connection.columns(table_name).map do |column|
          field_spec = field_spec_for(column.name)
          level, source = classify(@models, field_spec&.data_classification, roles[column.name])

          Column.new(column.name, column.sql_type, tier(level), source, anonymization_type || field_spec&.anonymize_using, @models, level)
        end
      end

      private

      # The same table always gets the same representative model, whatever order the models were loaded in:
      # base classes first, then by name.
      def sort_models(models)
        models.each_with_index.sort_by { |model, index| [model.try(:base_class) == model ? 0 : 1, model.name.to_s, index] }.map(&:first)
      end

      # `models` is ordered most specific first.
      def classify(models, field_level, role = nil)
        if field_level
          [field_level, "Field"]
        elsif (role_level = role && ActiveRecord::DataClassification.config.field_classification_defaults[role])
          [role_level, "Structural (#{role})"]
        elsif (model = class_default_model(models))
          [model.data_classification, model.name]
        else
          [Levels::PENDING, nil]
        end
      end

      def aggregate_column(name, type, models)
        level, source = classify(models, nil)
        Column.new(name, type, tier(level), source, anonymization_type, models, level)
      end

      def class_default_model(models)
        models.find { |model| model.try(:data_classification) }
      end

      # Models that share a table share its columns, so two different class defaults are ambiguous. The only way
      # to give two columns of one table different ids is a field-level tag.
      def assert_one_class_default
        defaults = @models.filter_map { |model| (level = model.try(:data_classification)) && [model.name, level] }

        defaults.map(&:last).uniq.size <= 1 or
          raise ConfigurationError, "#{table_name}: models disagree on the class default (#{defaults.map { |pair| pair.join('=') }.join(', ')}); " \
                                    "tag the differing columns at field level instead"
      end

      def tier(level)
        (Levels::TIERS[level] || ActiveRecord::DataClassification.config.default_classification).to_s
      end

      # Clone handling is a table-level rule: a class default in a Confidential tier truncates every column.
      def anonymization_type
        if (model = class_default_model(@models)) && Levels.confidential?(model.data_classification)
          "Truncated"
        end
      end

      def field_spec_for(column_name)
        @models.each do |model|
          (field_spec = model.try(:field_specs)&.[](column_name)) and return field_spec
        end
        nil
      end

      # column name => role. Reflection decides the role; only the configured ids decide what the role is worth.
      def structural_roles
        roles = {}
        add_roles(roles, @model.try(:primary_key), :primary_key)
        @models.each { |model| add_belongs_to_roles(roles, model) }
        add_roles(roles, @model.try(:inheritance_column), :sti_type)
        add_roles(roles, @model.try(:timestamp_attributes_for_create_in_model), :created_at)
        add_roles(roles, @model.try(:timestamp_attributes_for_update_in_model), :updated_at)
        add_roles(roles, @model.try(:locking_column), :lock_version)
        roles
      end

      def add_belongs_to_roles(roles, model)
        Array(model.try(:reflect_on_all_associations, :belongs_to)).each do |reflection|
          add_roles(roles, reflection.foreign_key, :belongs_to_foreign_key)
          reflection.polymorphic? and add_roles(roles, reflection.foreign_type, :polymorphic_type)
        end
      end

      def add_roles(roles, column_names, role)
        Array(column_names).each { |name| roles[name.to_s] ||= role }
      end

      def find_server_type(table_name)
        case table_name
        when /number_attributions_partitioned/
          "attr"
        when  /\Acf_.*/
          "shard"
        else
          "common"
        end
      end

      def connection
        ActiveRecord::Base.connection
      end
    end
  end
end

if defined?(Aggregate)
  require_relative 'aggregate/extension'
  ActiveRecord::DataClassification::ModelReflection.include(ActiveRecord::DataClassification::Aggregate::Extension)
end
