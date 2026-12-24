# frozen_string_literal: true

require_relative '../levels'

module ActiveRecord
  module DataClassification
    module DeclareSchema
      # Prepended to ::DeclareSchema::Model::FieldSpec.
      #
      # declare_schema keeps any field option it does not know as unvalidated metadata, so a misspelled key
      # (data_clasification:) or a bad value (:buisness) would otherwise be ignored without a trace. This
      # validates both when the field is declared, which is when the model class loads.
      module Extension
        OPTIONS = [:data_classification, :anonymize_using].freeze
        RENAMED = { data_security: :data_classification }.freeze

        class << self
          def install
            ::DeclareSchema::Model::FieldSpec.include?(self) or ::DeclareSchema::Model::FieldSpec.prepend(self)
          end

          def validate!(model, name, options)
            where = "#{model}##{name}"
            reject_renamed!(where, options)
            reject_misspelled!(where, options)
            options.key?(:data_classification) and validate_level!(where, options[:data_classification])
          end

          private

          def reject_renamed!(where, options)
            RENAMED.each do |old, new|
              options.key?(old) and raise ConfigurationError, "#{where}: #{old}: was renamed to #{new}: (#{Levels::RENAMED_MESSAGE})"
            end
          end

          def reject_misspelled!(where, options)
            options.each_key do |key|
              (suggestion = misspelling_of(key)) and raise ArgumentError, "#{where}: unknown option #{key}:, did you mean #{suggestion}:?"
            end
          end

          def validate_level!(where, level)
            Levels.normalize(level)
          rescue ArgumentError => ex
            raise ArgumentError, "#{where}: #{ex.message}"
          end

          def known_options
            ::DeclareSchema::Model::FieldSpec.const_defined?(:VALID_OPTIONS) ? ::DeclareSchema::Model::FieldSpec::VALID_OPTIONS : []
          end

          # Only a near miss of one of this gem's options is an error; any other unknown option is still
          # declare_schema's to keep.
          def misspelling_of(key)
            return nil if OPTIONS.include?(key) || RENAMED.key?(key) || known_options.include?(key)

            suggestion = defined?(::DidYouMean::SpellChecker) && ::DidYouMean::SpellChecker.new(dictionary: OPTIONS + RENAMED.keys).correct(key).first
            suggestion || (key.to_s.include?('classif') ? :data_classification : nil)
          end
        end

        def initialize(model, name, type, position: 0, **options)
          Extension.validate!(model, name, options)
          super
        end

        def ruby_default
          @options[:ruby_default]
        end

        def anonymize_using
          @options[:anonymize_using]
        end

        # The contract id ("direct-identifier") for this field, or nil when the field is not tagged.
        def data_classification
          (level = @options[:data_classification]) && Levels.normalize(level)
        end
      end
    end
  end
end
