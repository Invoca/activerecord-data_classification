# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::ModelAnnotation do
  subject(:model) { Class.new { include ActiveRecord::DataClassification::ModelAnnotation } }

  describe '.data_classification' do
    subject { model.data_classification(level) }

    before { model.data_classification(:business) }

    context 'when no level is specified' do
      let(:level) { nil }

      it { is_expected.to eq("business") }
      it { expect { subject }.to_not change(model, :_data_classification) }
    end

    context 'when an unknown level is specified' do
      let(:level) { :Invalid }

      it { expect { subject }.to raise_error(ArgumentError, /Unknown data classification :Invalid/) }
    end

    context 'when a retired data_security value is specified' do
      let(:level) { :Confidential }

      it { expect { subject }.to raise_error(ArgumentError, /retired data_security value/) }
    end

    context 'when a misspelled level is specified' do
      let(:level) { :direct_identifer }

      it { expect { subject }.to raise_error(ArgumentError, /Did you mean :direct_identifier\?/) }
    end

    context 'when a valid level is specified' do
      let(:level) { :direct_identifier }

      it { is_expected.to eq("direct-identifier") }
      it { expect { subject }.to change(model, :_data_classification).from("business").to("direct-identifier") }
    end

    context 'when the class has no level' do
      subject { Class.new { include ActiveRecord::DataClassification::ModelAnnotation }.data_classification }

      it { is_expected.to be_nil }
    end
  end

  describe '.data_security' do
    it 'fails with a message that names the rename' do
      expect { model.data_security(:Confidential) }.to raise_error(
        ActiveRecord::DataClassification::ConfigurationError,
        /data_security was renamed to data_classification and now takes the nine contract ids \(retired values: Public, Private, Confidential\)/
      )
    end

    it 'fails when a model class body is loaded' do
      expect { define_model("Stale", "teams") { data_security :Confidential } }.to raise_error(
        ActiveRecord::DataClassification::ConfigurationError, /\AStale: data_security was renamed/
      )
    end
  end

  describe '.confidential?' do
    subject { model.confidential? }

    context 'when the class has no level' do
      it { is_expected.to be(false) }
    end

    [:credential, :direct_identifier, :indirect_identifier, :protected, :infra_secret].each do |level|
      context "when the level is :#{level}" do
        before { model.data_classification(level) }

        it { is_expected.to be(true) }
      end
    end

    [:external_id, :internal_id, :business, :none].each do |level|
      context "when the level is :#{level}" do
        before { model.data_classification(level) }

        it { is_expected.to be(false) }
      end
    end
  end
end
