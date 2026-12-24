# frozen_string_literal: true

# Models for the specs. A model is named before its body runs (declare_schema error messages use the name) and
# registered as the constant it names, so belongs_to class_name: lookups resolve the way they do in an app.
class ClassifiedBase < ActiveRecord::Base
  self.abstract_class = true
  include ActiveRecord::DataClassification::ModelAnnotation
end

module ModelHelpers
  def define_model(name, table, parent: ClassifiedBase, &body)
    klass = Class.new(parent)
    klass.define_singleton_method(:name) { name }
    klass.define_singleton_method(:to_s) { name }
    klass.table_name = table if parent == ClassifiedBase
    *namespace, const = name.split("::")
    owner = namespace.empty? ? Object : Object.const_get(namespace.join("::"))
    owner.const_defined?(const, false) and owner.send(:remove_const, const)
    owner.const_set(const, klass)
    defined_models << name
    defined_classes << klass
    klass.class_eval(&body) if body
    klass
  end

  def defined_models
    @defined_models ||= []
  end

  # A removed constant's class stays in ObjectSpace until it is collected, so a spec that reports on the models in
  # ObjectSpace limits it to the models this example defined.
  def defined_classes
    @defined_classes ||= []
  end

  def only_defined_models_in_object_space
    allow(ObjectSpace).to receive(:each_object).with(Class) { |&block| defined_classes.each(&block) }
  end

  def remove_defined_models
    defined_models.reverse_each do |name|
      *namespace, const = name.split("::")
      owner = if namespace.empty?
                Object
              else
                namespace.reduce(Object) do |scope, part|
                  scope&.const_defined?(part, false) ? scope.const_get(part, false) : nil
                end
              end
      owner&.const_defined?(const, false) and owner.send(:remove_const, const)
    end
    defined_models.clear
  end

  def reflect(table, *models)
    ActiveRecord::DataClassification::ModelReflection.new(table, models).columns.to_h { |column| [column.column, column] }
  end

  def team_model
    define_model("Team", "teams") { declare_schema { string :name, limit: 255 } }
  end

  # A model whose fields cover each precedence rule: two field tags, an untagged field, and the structural columns.
  def person_model(class_level: :direct_identifier)
    team_model
    define_model("Person", "people") do
      class_level and data_classification(class_level)
      declare_schema do
        string :email, limit: 255, data_classification: :credential
        string :nickname, limit: 255, data_classification: :"indirect-identifier"
        string :notes, limit: 255
        text :aggregate_storage, limit: 0xffff, null: true
      end
      belongs_to :team, class_name: "Team", optional: true
      belongs_to :owner, polymorphic: true, optional: true
    end
  end
end
