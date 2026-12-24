# frozen_string_literal: true

require_relative 'levels'

module ActiveRecord
  module DataClassification
    class ConfigurationError < StandardError; end

    class Configuration
      # The structural roles a column can have, decided from ActiveRecord reflection (never from a column name).
      FIELD_ROLES = [
        :primary_key,
        :belongs_to_foreign_key,
        :polymorphic_type,
        :sti_type,
        :created_at,
        :updated_at,
        :lock_version
      ].freeze

      # The InfoSec tiers a column nothing classifies is reported as.
      TIER_NAMES = Levels::TIERS.values.uniq.freeze

      # ignored_tables: tables with no model that are left out of the report. A table with no model that is not
      #   listed here is still reported, as a table-only entry whose columns are all PENDING_CLASSIFICATION.
      attr_accessor :ignored_tables,
                    :excluded_table_patterns

      attr_reader :default_classification,
                  :classified_class_names,
                  :field_classification_defaults,
                  :load_models_block,
                  :table_name_transformer_block

      def initialize
        @default_classification        = :Private
        @load_models_block             = -> { }
        @table_name_transformer_block  = ->(table_name) { table_name }
        @classified_class_names        = {}
        @field_classification_defaults = {}
        @excluded_table_patterns       = []
        @ignored_tables                = [
          "schema_migrations",
          "ar_internal_metadata",
        ]
      end

      # The InfoSec tier (:Public, :Private, :Confidential or :TopSecret) reported for a column that is still
      # PENDING_CLASSIFICATION.
      def default_classification=(tier)
        TIER_NAMES.include?(tier) or raise ConfigurationError, "default_classification must be one of #{TIER_NAMES.inspect}; got #{tier.inspect}"
        @default_classification = tier
      end

      # { "Some::Model" => :direct_identifier }: a class default for classes the app cannot annotate itself.
      def classified_class_names=(names)
        names.is_a?(Hash) or raise ConfigurationError, "classified_class_names must be a Hash of class name => contract id; got #{names.inspect}"
        @classified_class_names = names.to_h do |class_name, level|
          [class_name.to_s, normalize_level(level, "classified_class_names[#{class_name.inspect}]")]
        end.freeze
      end

      # { primary_key: :internal_id, created_at: :business }: the contract id each structural role gets. A role
      # that is absent gets no id of its own and falls through to the class default. The gem has no built-in ids.
      def field_classification_defaults=(defaults)
        defaults.is_a?(Hash) or raise ConfigurationError,
                                      "field_classification_defaults must be a Hash of role => contract id; got #{defaults.inspect}"
        @field_classification_defaults =
          defaults.to_h { |role, level| [normalize_role(role), normalize_level(level, "field_classification_defaults[#{role.inspect}]")] }.freeze
      end

      # Removed in 0.2.0. Defined only so that a stale setting fails with the rename.
      def confidential_class_names(*)
        raise ConfigurationError, "confidential_class_names was renamed to classified_class_names, a Hash of class name => contract id"
      end

      def confidential_class_names=(*)
        confidential_class_names
      end

      def load_models(&block)
        @load_models_block = block
      end

      def transform_table_name(&block)
        @table_name_transformer_block = block
      end

      private

      def normalize_level(level, setting)
        Levels.normalize(level)
      rescue ArgumentError => ex
        raise ConfigurationError, "#{setting}: #{ex.message}"
      end

      def normalize_role(role)
        symbol = role.to_s.to_sym
        FIELD_ROLES.include?(symbol) and return symbol

        suggestion = defined?(::DidYouMean::SpellChecker) && ::DidYouMean::SpellChecker.new(dictionary: FIELD_ROLES).correct(symbol).first
        raise ConfigurationError, "Unknown field classification role #{role.inspect}; expected one of #{FIELD_ROLES.inspect}" +
                                  (suggestion ? ". Did you mean #{suggestion.inspect}?" : "")
      end
    end
  end
end
