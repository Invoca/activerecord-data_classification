# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::Levels do
  it "has the nine contract ids" do
    expect(described_class::IDS).to eq(
      ['infra-secret', 'credential', 'direct-identifier', 'indirect-identifier', 'protected', 'external-id', 'internal-id', 'business', 'none']
    )
  end

  it "maps each id to its InfoSec tier" do
    expect(described_class::TIERS).to eq(
      "infra-secret" => :TopSecret,
      "credential" => :Confidential, "direct-identifier" => :Confidential, "indirect-identifier" => :Confidential, "protected" => :Confidential,
      "external-id" => :Private, "internal-id" => :Private, "business" => :Private,
      "none" => :Public
    )
  end

  describe ".normalize" do
    described_class::IDS.each do |id|
      it "normalizes #{id} from the symbol, the hyphenated symbol and the string" do
        expect([id.tr("-", "_").to_sym, id.to_sym, id].map { |value| described_class.normalize(value) }).to all(eq(id))
      end
    end

    it "suggests the nearest id for a typo" do
      expect { described_class.normalize(:direct_identifer) }.to raise_error(ArgumentError, /Did you mean :direct_identifier\?/)
    end

    [:Public, :Private, :Confidential].each do |retired|
      it "rejects the retired data_security value #{retired} and says so" do
        expect { described_class.normalize(retired) }.to raise_error(ArgumentError, /#{retired.inspect} is a retired data_security value/)
      end
    end

    it "rejects nil" do
      expect { described_class.normalize(nil) }.to raise_error(ArgumentError, /Unknown data classification nil/)
    end
  end

  describe ".confidential?" do
    it "is true for the TopSecret and Confidential tiers only" do
      expect(described_class::IDS.select { |id| described_class.confidential?(id) }).to eq(
        ['infra-secret', 'credential', 'direct-identifier', 'indirect-identifier', 'protected']
      )
    end

    it "is false for no id" do
      expect(described_class.confidential?(nil)).to be(false)
    end
  end
end
