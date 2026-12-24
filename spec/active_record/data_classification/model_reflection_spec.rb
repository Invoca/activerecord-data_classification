# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::ModelReflection do
  let(:pending_id) { ActiveRecord::DataClassification::Levels::PENDING }

  let(:role_defaults) do
    {
      primary_key: :internal_id, belongs_to_foreign_key: :internal_id, polymorphic_type: :internal_id, sti_type: :internal_id,
      created_at: :business, updated_at: :business, lock_version: :business
    }
  end

  def configure_roles(defaults = role_defaults)
    ActiveRecord::DataClassification.configure { |config| config.field_classification_defaults = defaults }
  end

  def classifications(columns)
    columns.transform_values(&:classification)
  end

  describe 'precedence' do
    before { configure_roles }

    let(:columns) { reflect("people", person_model) }

    it 'takes a field-level tag over the class default' do
      expect(columns.values_at("email", "nickname").map { |c| [c.classification, c.sensitivity_source] }).to eq(
        [["credential", "Field"], ["indirect-identifier", "Field"]]
      )
    end

    it 'takes the class default for an untagged content column' do
      expect(columns["notes"].to_a.values_at(2, 3, 6)).to eq(["Confidential", "Person", "direct-identifier"])
    end

    it 'takes a structural role over the class default' do
      expect(columns["id"].to_a.values_at(2, 3, 6)).to eq(["Private", "Structural (primary_key)", "internal-id"])
    end

    it 'takes a field-level tag over a structural role' do
      klass = define_model("Team", "teams") do
        declare_schema { string :name, limit: 255 }
        declare_schema(default_schema: false) { datetime :created_at, null: true, data_classification: :protected }
      end

      expect(reflect("teams", klass)["created_at"].to_a.values_at(3, 6)).to eq(["Field", "protected"])
    end

    it 'is PENDING_CLASSIFICATION, at the configured tier, when nothing classifies the column' do
      klass = define_model("UntaggedThing", "untagged_things") { declare_schema { string :label, limit: 255 } }
      column = reflect("untagged_things", klass)["label"]

      expect([column.classification, column.sensitivity, column.sensitivity_source]).to eq([pending_id, "Private", nil])
    end

    it 'reports the configured default tier for a PENDING_CLASSIFICATION column' do
      ActiveRecord::DataClassification.configure { |config| config.default_classification = :Confidential }
      klass = define_model("UntaggedThing", "untagged_things") { declare_schema { string :label, limit: 255 } }

      expect(reflect("untagged_things", klass)["label"].sensitivity).to eq("Confidential")
    end

    it 'reports the InfoSec tier of the id' do
      expect(columns.values_at("email", "nickname", "notes",
                               "id").map(&:sensitivity)).to eq(['Confidential', 'Confidential', 'Confidential', 'Private'])
    end
  end

  describe 'structural roles' do
    it 'gets every one of the seven roles its configured id, ahead of the class default' do
      configure_roles

      columns = classifications(reflect("people", person_model))
      roles   = ['id', 'team_id', 'owner_id', 'owner_type', 'type', 'lock_version', 'created_at', 'updated_at']

      expect(columns.slice(*roles)).to eq(
        "id" => "internal-id", "team_id" => "internal-id", "owner_id" => "internal-id", "owner_type" => "internal-id",
        "type" => "internal-id", "lock_version" => "business", "created_at" => "business", "updated_at" => "business"
      )
    end

    it 'follows the configured ids, not ids built into the gem' do
      configure_roles(primary_key: :external_id, polymorphic_type: :none, sti_type: :protected, created_at: :none)
      columns = classifications(reflect("people", person_model))

      expect(columns.slice("id", "owner_type", "type",
                           "created_at")).to eq("id" => "external-id", "owner_type" => "none", "type" => "protected", "created_at" => "none")
    end

    it 'falls through to the class default for a role with no configured id' do
      configure_roles(primary_key: :internal_id)
      columns = classifications(reflect("people", person_model))

      expect(columns.slice("id", "team_id", "created_at", "lock_version")).to eq(
        "id" => "internal-id", "team_id" => "direct-identifier", "created_at" => "direct-identifier", "lock_version" => "direct-identifier"
      )
    end

    it 'falls through to PENDING_CLASSIFICATION when there is no class default either' do
      klass = define_model("UntaggedThing", "untagged_things") { declare_schema { string :label, limit: 255 } }

      expect(classifications(reflect("untagged_things", klass)).values.uniq).to eq([pending_id])
    end

    it 'decides the role from reflection, not from the column name' do
      configure_roles
      # reported_things.team_id has no belongs_to here, so it is only a column called team_id.
      klass = define_model("ReportedThing", "reported_things") { declare_schema { integer :team_id, limit: 4, null: true } }

      expect(reflect("reported_things", klass)["team_id"].classification).to eq(pending_id)
    end

    it 'gives a belongs_to foreign key its role even when the key is named differently' do
      configure_roles
      team_model
      klass = define_model("ReportedThing", "reported_things") do
        declare_schema { string :label, limit: 255 }
        belongs_to :squad, class_name: "Team", foreign_key: :team_id, optional: true
      end

      expect(reflect("reported_things", klass)["team_id"].classification).to eq("internal-id")
    end

    it 'gives the primary key of a model that renames it its role' do
      configure_roles
      klass = define_model("UntaggedThing", "untagged_things") do
        self.primary_key = "label"
      end

      expect(reflect("untagged_things", klass)["label"].classification).to eq("internal-id")
    end

    it 'gives a STI type column its role' do
      configure_roles
      klass = person_model(class_level: nil)

      expect(reflect("people", klass)["type"].to_a.values_at(3, 6)).to eq(["Structural (sti_type)", "internal-id"])
    end

    it 'gives a column that is not the STI column no role when the model disables inheritance' do
      configure_roles
      klass = define_model("Person", "people") do
        self.inheritance_column = nil
        declare_schema { string :notes, limit: 255 }
      end

      expect(reflect("people", klass)["type"].classification).to eq(pending_id)
    end
  end

  describe 'clone handling' do
    it 'truncates every column of a table whose class default is in a Confidential tier' do
      expect(reflect("people", person_model).values.map(&:anonymization).uniq).to eq(["Truncated"])
    end

    it 'truncates for a TopSecret class default' do
      klass = define_model("Team", "teams") { data_classification :infra_secret }

      expect(reflect("teams", klass).values.map(&:anonymization).uniq).to eq(["Truncated"])
    end

    it 'does not truncate for a class default below Confidential' do
      klass = define_model("Team", "teams") { data_classification :business }

      expect(reflect("teams", klass).values.map(&:anonymization).uniq).to eq([nil])
    end

    it 'does not truncate for a Confidential field tag alone, and keeps the field hint' do
      klass = define_model("Team", "teams") do
        declare_schema do
          string :name, limit: 255, data_classification: :direct_identifier, anonymize_using: :name
        end
      end
      columns = reflect("teams", klass)

      expect([columns["name"].anonymization, columns["id"].anonymization]).to eq([:name, nil])
    end
  end

  describe 'models that share a table (STI)' do
    let(:base)  { person_model(class_level: :direct_identifier) }
    let(:child) { define_model("Person::Vip", "people", parent: base) }

    before { configure_roles }

    it 'gives a child the base class default' do
      column = reflect("people", child, base)["notes"]

      expect(column.to_a.values_at(3, 6)).to eq(["Person", "direct-identifier"])
    end

    it 'raises when the models disagree on the class default' do
      conflicting = define_model("Person::Vip", "people", parent: base) { data_classification :business }

      expect { reflect("people", base, conflicting) }.to raise_error(
        ActiveRecord::DataClassification::ConfigurationError,
        /people: models disagree on the class default \(Person=direct-identifier, Person::Vip=business\)/
      )
    end

    it 'does not raise when the models agree, and not when only one has a default' do
      agreeing = define_model("Person::Vip", "people", parent: base) { data_classification :direct_identifier }

      expect { reflect("people", base, agreeing) }.not_to raise_error
    end

    it 'reads the field tags of the child as well as the base' do
      tagged_child = define_model("Person::Vip", "people", parent: base) do
        declare_schema do
          string :tier, limit: 255, null: true, data_classification: :business
        end
      end

      expect(reflect("people", base, tagged_child)["email"].classification).to eq("credential")
    end
  end

  describe 'which model represents a table' do
    it 'is the base class, then the first by name, whatever order the models are given in' do
      zebra  = define_model("Zebra", "teams") { declare_schema { string :name, limit: 255, data_classification: :protected } }
      apple  = define_model("Apple", "teams") { declare_schema { string :name, limit: 255, data_classification: :business } }
      child  = define_model("Aardvark", "teams", parent: zebra)

      names = [[zebra, apple, child], [child, apple, zebra], [apple, child, zebra]].map do |models|
        reflection = described_class.new("teams", models)
        [reflection.model_name, reflection.columns.find { |c| c.column == "name" }.classification]
      end

      expect(names.uniq).to eq([["Apple", "business"]])
    end

    it 'lists the models of a column in name order' do
      first, second = define_model("Beta", "teams"), define_model("Alpha", "teams")

      expect(described_class.new("teams", [first, second]).columns.first.models.map(&:name)).to eq(['Alpha', 'Beta'])
    end
  end

  describe 'a table with no model' do
    subject(:reflection) { described_class.new("calls_in_progress_current_calls", []) }

    before { configure_roles }

    it 'reflects every column as PENDING_CLASSIFICATION, at the configured tier' do
      expect(reflection.columns.map { |c| [c.column, c.classification, c.sensitivity, c.sensitivity_source, c.anonymization, c.models] }).to eq(
        [
          ["id", pending_id, "Private", nil, nil, []],
          ["call_id", pending_id, "Private", nil, nil, []],
          ["state", pending_id, "Private", nil, nil, []]
        ]
      )
    end

    it 'has no model name' do
      expect(reflection.model_name).to be_nil
    end
  end
end
