# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActiveRecord::DataClassification::Aggregate::Extension do
  let(:model) do
    person_model(class_level: :protected).tap do |klass|
      klass.class_eval do
        include Aggregate::Container
        store_aggregates_using :aggregate_storage
        aggregate_attribute :pin_hint, :string
        aggregate_attribute :visits, Aggregate::Attribute::List.new(Aggregate::Attribute::IntegerHandler.new)
        aggregate_attribute :version, Aggregate::Attribute::SchemaVersion.new
      end
    end
  end

  let(:columns) { reflect("people", model) }
  let(:path)    { ->(name) { "aggregate_storage->\"$.#{name}\"" } }

  it 'adds a column per aggregate attribute' do
    expect(columns.keys.grep(/\Aaggregate_storage->/)).to eq(['pin_hint', 'visits', 'schema_version'].map { |name| path.call(name) })
  end

  it 'classifies a JSON path from the class default' do
    expect(columns[path.call("pin_hint")].to_a.values_at(2, 3, 4, 6)).to eq(["Confidential", "Person", "Truncated", "protected"])
  end

  it 'types lists and the schema version' do
    expect(columns.values_at(path.call("visits"), path.call("schema_version")).map(&:type)).to eq(["list of integer", "schema_version"])
  end

  it 'is PENDING_CLASSIFICATION when the class has no default' do
    unclassified = person_model(class_level: nil).tap do |klass|
      klass.class_eval do
        include Aggregate::Container
        store_aggregates_using :aggregate_storage
        aggregate_attribute :pin_hint, :string
      end
    end

    expect(reflect("people", unclassified)[path.call("pin_hint")].classification).to eq("PENDING_CLASSIFICATION")
  end

  it 'lets a nested aggregate class default win over its owner' do
    nested = define_model("Nested", "teams") do
      data_classification :credential
      include Aggregate::Container
      aggregate_attribute :token, :string
    end
    owner = person_model(class_level: :protected).tap do |klass|
      klass.class_eval do
        include Aggregate::Container
        store_aggregates_using :aggregate_storage
        aggregate_attribute :nested, Aggregate::Attribute::NestedAggregate.new(nested.name)
      end
    end

    expect(reflect("people", owner)["aggregate_storage->\"$.nested.token\""].classification).to eq("credential")
  end
end
