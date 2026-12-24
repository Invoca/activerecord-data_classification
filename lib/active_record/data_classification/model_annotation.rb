# frozen_string_literal: true

require_relative 'levels'

# Classifies a model's data with one of the nine contract ids.
# The class-level id is only a default for the model's columns: a field-level data_classification: option wins.
module ActiveRecord
  module DataClassification
    module ModelAnnotation
      extend ActiveSupport::Concern

      module ClassMethods
        # `data_classification :direct_identifier` sets the class default. With no argument it returns the
        # contract id ("direct-identifier"), or nil when the class has no default.
        def data_classification(level = nil)
          level and self._data_classification = Levels.normalize(level)
          _data_classification
        end

        def confidential?
          Levels.confidential?(_data_classification)
        end

        # Removed in 0.2.0. Defined only so that a stale tag fails when the class loads, naming the rename.
        def data_security(*)
          raise ConfigurationError, "#{name || inspect}: #{Levels::RENAMED_MESSAGE}"
        end
      end

      included do
        class_attribute :_data_classification

        if defined?(::DeclareSchema)
          require_relative 'declare_schema/extension'
          DeclareSchema::Extension.install
        end
      end
    end
  end
end
