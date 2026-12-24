# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'digest'
require 'rbconfig'

# ObjectSpace has no stable order, so the report must not depend on it: each process below builds the models in a
# different order, with a different heap, and must still print the same bytes.
RSpec.describe 'Report determinism' do
  let(:script) { File.expand_path("../../support/report_process.rb", __dir__) }
  let(:lib)    { File.expand_path("../../../lib", __dir__) }

  def generate_in_new_process(seed)
    output, error, status = Open3.capture3(RbConfig.ruby, "-I", lib, script, seed.to_s)
    status.success? or raise "report process (seed #{seed}) failed:\n#{error}"
    output
  end

  it 'gives identical bytes from separate processes that load the models in different orders' do
    outputs = [1, 2, 3, 4].map { |seed| generate_in_new_process(seed) }

    expect(outputs.map { |output| Digest::SHA256.hexdigest(output) }.uniq.size).to eq(1)
  end

  it 'reports every table and the contract ids, so equality is not between empty outputs' do
    output = generate_in_new_process(1)

    expect(output.lines.map do |line|
             line.split("\t")[1]
           end.uniq).to eq(['Table', 'calls_in_progress_current_calls', 'people', 'reported_things', 'teams', 'untagged_things'])
    expect(output).to include("\tcredential\n", "\tinternal-id\n", "\tPENDING_CLASSIFICATION\n")
  end
end
