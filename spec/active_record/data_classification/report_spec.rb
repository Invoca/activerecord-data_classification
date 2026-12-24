# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::Report do
  let(:tables) { ['reported_things', 'teams', 'calls_in_progress_current_calls', 'schema_migrations'] }

  before do
    thing = define_model("ReportedThing", "reported_things") do
      declare_schema do
        string :label, limit: 255
        string :secret, limit: 255, data_classification: :credential
      end
      belongs_to :team, class_name: "Team", optional: true
    end
    team = team_model

    ActiveRecord::DataClassification.configure do |config|
      config.classified_class_names = { "ReportedThing" => :protected }
      config.field_classification_defaults = { primary_key: :internal_id, belongs_to_foreign_key: :internal_id, created_at: :business }
      config.load_models { [thing, team] }
    end
    allow(ActiveRecord::DataClassification::TableSpace).to receive(:all_tables).and_return(tables)
    only_defined_models_in_object_space
  end

  describe '.rows' do
    subject(:rows) { described_class.rows.group_by { |row| row["Table"] }.transform_values { |list| list.to_h { |row| [row["Column"], row] } } }

    it 'carries the contract id of each column, from the field tag, the structural role or the configured class' do
      expect(rows["reported_things"].values_at("label", "secret", "id", "team_id", "created_at").map { |row| row["Classification"] }).to eq(
        ['protected', 'credential', 'internal-id', 'internal-id', 'business']
      )
    end

    it 'carries the tier, the source and the clone handling' do
      expect(rows["reported_things"]["label"].values_at("Sensitivity", "Sensitivity Source", "Clone Handling", "Models", "Server Type")).to eq(
        ["Confidential", "ReportedThing", "Truncated", "ReportedThing", "common"]
      )
    end

    it 'reports a table with no model as a table-only entry, all PENDING_CLASSIFICATION, instead of raising' do
      expect(rows["calls_in_progress_current_calls"].values.map do |row|
               row.values_at("Column", "Classification", "Models", "Sensitivity Source", "Clone Handling")
             end).to eq(
               [
                 ["id", "PENDING_CLASSIFICATION", "", nil, nil],
                 ["call_id", "PENDING_CLASSIFICATION", "", nil, nil],
                 ["state", "PENDING_CLASSIFICATION", "", nil, nil]
               ]
             )
    end

    it 'leaves out a table with no model that is ignored' do
      expect(rows).not_to have_key("schema_migrations")
    end

    it 'reports an ignored table that has a model' do
      ignored_model = define_model("Migration", "schema_migrations") { declare_schema { string :version, limit: 255 } }
      ActiveRecord::DataClassification.configure { |config| config.load_models { ignored_model } }

      expect(rows).to have_key("schema_migrations")
    end

    it 'leaves out tables matching an excluded pattern, whether or not they have a model' do
      ActiveRecord::DataClassification.configure do |config|
        config.excluded_table_patterns = [/\Acalls_in_progress/, /\Ateams\z/]
        config.load_models { nil }
      end

      expect(rows.keys).to eq(["reported_things"])
    end

    it 'applies the table name transformer' do
      ActiveRecord::DataClassification.configure do |config|
        config.transform_table_name { |name| "db.#{name}" }
        config.load_models { nil }
      end

      expect(rows.keys).to eq(['db.calls_in_progress_current_calls', 'db.reported_things', 'db.teams'])
    end

    it 'is in table order, with the tables that have no model among the rest' do
      expect(described_class.rows.map { |row| row["Table"] }.uniq).to eq(['calls_in_progress_current_calls', 'reported_things', 'teams'])
    end
  end

  describe '.generate' do
    subject(:csv) { described_class.generate }

    it 'has a ninth column, Classification' do
      expect(csv.lines.first.chomp.split("\t")).to eq(
        ["Server Type", "Table", "Column", "Type", "Sensitivity", "Clone Handling", "Models", "Sensitivity Source", "Classification"]
      )
    end

    it 'has one line per row, each with nine fields' do
      lines = csv.lines.drop(1).map { |line| line.chomp.split("\t", -1) }

      expect([lines.size, lines.map(&:size).uniq]).to eq([described_class.rows.size, [9]])
    end

    it 'ends each reported_things line with its contract id' do
      expect(csv.lines.grep(/\Acommon\treported_things\tsecret\t/).first.chomp.split("\t").last).to eq("credential")
    end
  end
end
