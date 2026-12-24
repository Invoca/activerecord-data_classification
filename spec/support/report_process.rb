# frozen_string_literal: true

# Run as its own process by the determinism spec: builds the same models in an order chosen by the seed argument,
# perturbs the heap, generates the report and prints it. Two seeds must print the same bytes.
require_relative "database"
require_relative "aggregate_stub"
require "active_record/data_classification"
require_relative "model_helpers"

include ModelHelpers # rubocop:disable Style/MixinUsage

seed = Integer(ARGV.fetch(0))
random = Random.new(seed)

ActiveRecord::DataClassification.configure do |config|
  config.field_classification_defaults = { primary_key: :internal_id, belongs_to_foreign_key: :internal_id, created_at: :business,
updated_at: :business, lock_version: :business }
  config.classified_class_names = { "Zulu" => :protected }
  config.load_models { nil }
end

builders = [
  -> { team_model },
  -> { person_model },
  -> { define_model("Person::Vip", "people", parent: Object.const_get("Person")) },
  -> { define_model("Zulu", "reported_things") { declare_schema { string :label, limit: 255 } } },
  -> { define_model("Alpha", "untagged_things") { declare_schema { string :label, limit: 255 } } },
  -> { define_model("Beta", "untagged_things") { declare_schema { string :label, limit: 255, data_classification: :business } } }
]

# Parents are built before children, so shuffle only the independent ones.
order = [0, 1, 3, 4, 5].shuffle(random: random)
order.each { |index| builders[index].call }
builders[2].call
Array.new(random.rand(100..400)) { Class.new(ActiveRecord::Base) }

ActiveRecord::DataClassification::TableSpace.define_singleton_method(:all_tables) do
  ['untagged_things', 'teams', 'people', 'reported_things', 'calls_in_progress_current_calls']
end
$stdout.binmode
$stdout.write(ActiveRecord::DataClassification::Report.generate)
