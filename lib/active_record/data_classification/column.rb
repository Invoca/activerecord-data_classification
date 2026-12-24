# frozen_string_literal: true

module ActiveRecord
  module DataClassification
    # sensitivity is the InfoSec tier (Public, Private, Confidential, TopSecret); classification is the contract id,
    # or PENDING_CLASSIFICATION when nothing classifies the column.
    Column = Struct.new(
      :column,
      :type,
      :sensitivity,
      :sensitivity_source,
      :anonymization,
      :models,
      :classification
    ).freeze
  end
end
