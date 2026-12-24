# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::DeclareSchema::Extension do
  def declare(options)
    define_model("Declared", "teams") { declare_schema { string :name, **options } }
  end

  it 'stores a valid tag as the contract id' do
    expect(declare(data_classification: :direct_identifier).field_specs["name"].data_classification).to eq("direct-identifier")
  end

  it 'accepts the hyphenated and string forms' do
    expect(declare(data_classification: "direct-identifier").field_specs["name"].data_classification).to eq("direct-identifier")
  end

  it 'has no tag on an untagged field' do
    expect(declare({}).field_specs["name"].data_classification).to be_nil
  end

  it 'still keeps the SQL options and the anonymization hint' do
    spec = declare(limit: 40, null: true, anonymize_using: :obfuscate, data_classification: :business).field_specs["name"]
    expect([spec.limit, spec.null, spec.anonymize_using]).to eq([40, true, :obfuscate])
  end

  it 'keeps an unrelated unknown option as declare_schema metadata' do
    expect(declare(scopes: true).field_specs["name"].options[:scopes]).to be(true)
  end

  describe 'a bad value' do
    it 'raises when the field is declared, naming the model and field' do
      expect do
        declare(data_classification: :direct_identifer)
      end.to raise_error(ArgumentError,
                         /\ADeclared#name: Unknown data classification :direct_identifer.*Did you mean :direct_identifier\?/)
    end

    it 'rejects a retired value' do
      expect { declare(data_classification: :Confidential) }.to raise_error(ArgumentError, /retired data_security value/)
    end

    it 'rejects an explicit nil' do
      expect { declare(data_classification: nil) }.to raise_error(ArgumentError, /Unknown data classification nil/)
    end
  end

  describe 'a misspelled option key' do
    %i[data_clasification data_classifcation data_classificaton data_classifications dataclassification classification].each do |key|
      it "raises for #{key}:" do
        expect do
          declare(key => :business)
        end.to raise_error(ArgumentError, /\ADeclared#name: unknown option #{key}:, did you mean data_classification:\?/)
      end
    end

    it 'raises for a misspelled anonymize_using:' do
      expect { declare(anonymise_using: :obfuscate) }.to raise_error(ArgumentError, /did you mean anonymize_using:\?/)
    end
  end

  describe 'the old option' do
    it 'raises with the rename' do
      expect { declare(data_security: :Confidential) }.to raise_error(
        ActiveRecord::DataClassification::ConfigurationError,
        /\ADeclared#name: data_security: was renamed to data_classification: .*now takes the nine contract ids/
      )
    end
  end

  describe 'a belongs_to' do
    it 'does not take the option, so a foreign key gets its id from its structural role' do
      team_model
      expect do
        define_model("Member", "people") do
          belongs_to :team, class_name: "Team", data_classification: :internal_id
        end
      end.to raise_error(ArgumentError, /Unknown key: :data_classification/)
    end
  end

  it 'is installed once however many models include the annotation' do
    3.times { Class.new(ActiveRecord::Base) { include ActiveRecord::DataClassification::ModelAnnotation } }
    expect(DeclareSchema::Model::FieldSpec.ancestors.count(described_class)).to eq(1)
  end
end
