# frozen_string_literal: true

# The aggregate gem is private, so it cannot be a dependency of this public gem. The gem's aggregate extension
# reads only the small surface below, which this stands in for. Define it before the gem is loaded: the extension
# is included only when ::Aggregate is already defined.
module Aggregate
  module Attribute
    StringHandler  = Class.new
    IntegerHandler = Class.new
    ForeignKey     = Class.new
    SchemaVersion  = Class.new

    # A list of builtins, or of nested aggregates when element_helper is a NestedAggregate.
    List = Struct.new(:element_helper)

    # An aggregate class nested inside another.
    NestedAggregate = Struct.new(:class_name)
  end

  module AttributeHandler
    BUILTIN_TYPES = { string: Attribute::StringHandler, integer: Attribute::IntegerHandler }.freeze
  end

  # What a model that stores aggregates provides to the extension.
  module Container
    def self.included(base)
      base.extend(ClassMethods)
    end

    module ClassMethods
      def store_aggregates_using(field)
        @aggregate_storage_field = field
      end

      attr_reader :aggregate_storage_field

      def aggregated_attribute_handlers
        @aggregated_attribute_handlers ||= {}
      end

      def aggregate_attribute(name, handler)
        aggregated_attribute_handlers[name] = handler.is_a?(Symbol) ? Attribute.const_get("#{handler.to_s.capitalize}Handler").new : handler
      end
    end
  end
end
