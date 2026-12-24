# frozen_string_literal: true

require_relative "simplecov_helper"

require 'rspec_junit_formatter'
require_relative "support/database"
require_relative "support/aggregate_stub"
require "active_record/data_classification"
require_relative "support/model_helpers"

RSpec.configure do |config|
  config.add_formatter RspecJunitFormatter, ENV['JUNIT_OUTPUT'].presence || 'spec/reports/rspec.xml'

  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end
  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end
  config.shared_context_metadata_behavior = :apply_to_host_groups

  config.include ModelHelpers

  config.after do
    remove_defined_models
    ActiveRecord::DataClassification.configure { |_config| nil }
    ActiveRecord::DataClassification::ModelSpace.reset!
    ActiveRecord::DataClassification::TableSpace.reset!
  end

  RSpec::Support::ObjectFormatter.default_instance.max_formatted_output_length = 2_000
end
