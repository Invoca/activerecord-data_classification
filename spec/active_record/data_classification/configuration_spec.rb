# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::Configuration do
  subject(:config) { described_class.new }

  let(:error) { ActiveRecord::DataClassification::ConfigurationError }

  describe 'defaults' do
    it { expect(config.classified_class_names).to eq({}) }
    it { expect(config.field_classification_defaults).to eq({}) }
    it { expect(config.default_classification).to eq(:Private) }
    it { expect(config.ignored_tables).to eq(['schema_migrations', 'ar_internal_metadata']) }
  end

  describe '#classified_class_names=' do
    it 'normalizes the ids' do
      config.classified_class_names = { "Some::Model" => :direct_identifier, :Other => "protected" }
      expect(config.classified_class_names).to eq("Some::Model" => "direct-identifier", "Other" => "protected")
    end

    it 'rejects an unknown id, naming the class' do
      expect do
        config.classified_class_names = { "Some::Model" => :Confidential }
      end.to raise_error(error, /classified_class_names\["Some::Model"\]: .*retired/)
    end

    it 'rejects the 0.1.0 array form' do
      expect { config.classified_class_names = ["Some::Model"] }.to raise_error(error, /must be a Hash/)
    end
  end

  describe '#field_classification_defaults=' do
    it 'normalizes the roles and ids' do
      config.field_classification_defaults = { "primary_key" => :internal_id, :created_at => :business }
      expect(config.field_classification_defaults).to eq(primary_key: "internal-id", created_at: "business")
    end

    it 'accepts every role' do
      defaults = described_class::FIELD_ROLES.to_h { |role| [role, :business] }
      expect { config.field_classification_defaults = defaults }.not_to raise_error
    end

    it 'rejects an unknown id' do
      expect do
        config.field_classification_defaults = { primary_key: :internal_idd }
      end.to raise_error(error,
                         /field_classification_defaults\[:primary_key\]: .*Did you mean :internal_id\?/)
    end

    it 'rejects an unknown role, with a suggestion' do
      expect do
        config.field_classification_defaults = { primary_kay: :internal_id }
      end.to raise_error(error,
                         /Unknown field classification role :primary_kay.*Did you mean :primary_key\?/)
    end

    it 'rejects anything that is not a Hash' do
      expect { config.field_classification_defaults = [:primary_key] }.to raise_error(error, /must be a Hash/)
    end

    it 'leaves an absent role without an id' do
      config.field_classification_defaults = { primary_key: :internal_id }
      expect(config.field_classification_defaults).not_to have_key(:created_at)
    end
  end

  describe '#default_classification=' do
    it 'accepts an InfoSec tier' do
      config.default_classification = :Confidential
      expect(config.default_classification).to eq(:Confidential)
    end

    it 'rejects anything else' do
      expect { config.default_classification = :direct_identifier }.to raise_error(error, /default_classification must be one of/)
    end
  end

  describe 'confidential_class_names' do
    it 'fails with a message that names the rename, on read and on write' do
      expect { config.confidential_class_names }.to raise_error(error, /renamed to classified_class_names/)
      expect { config.confidential_class_names = ["Some::Model"] }.to raise_error(error, /renamed to classified_class_names/)
    end
  end

  describe 'ActiveRecord::DataClassification.configure' do
    it 'validates inside the block' do
      expect { ActiveRecord::DataClassification.configure { |c| c.field_classification_defaults = { nope: :business } } }.to raise_error(error)
    end
  end
end
