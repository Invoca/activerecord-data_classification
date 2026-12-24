# frozen_string_literal: true

module ActiveRecord
  module DataClassification
    # The nine contract classification ids and the InfoSec tier each one belongs to.
    module Levels
      TIERS = {
        "infra-secret"        => :TopSecret,
        "credential"          => :Confidential,
        "direct-identifier"   => :Confidential,
        "indirect-identifier" => :Confidential,
        "protected"           => :Confidential,
        "external-id"         => :Private,
        "internal-id"         => :Private,
        "business"            => :Private,
        "none"                => :Public
      }.freeze

      IDS                = TIERS.keys.freeze
      PENDING            = "PENDING_CLASSIFICATION"
      CONFIDENTIAL_TIERS = [:TopSecret, :Confidential].freeze

      # The values 0.1.x accepted for data_security. They are not contract ids.
      RETIRED = [:Public, :Private, :Confidential].freeze

      RENAMED_MESSAGE = "data_security was renamed to data_classification and now takes the nine contract ids " \
                        "(retired values: #{RETIRED.join(', ')})"

      class << self
        # :direct_identifier, :"direct-identifier" and "direct-identifier" all normalize to "direct-identifier".
        def normalize(value)
          id = value.to_s.tr("_", "-")
          IDS.include?(id) or raise ArgumentError, unknown_message(value)
          id
        end

        def tier(id)
          TIERS.fetch(id)
        end

        def confidential?(id)
          CONFIDENTIAL_TIERS.include?(TIERS[id])
        end

        def symbol_for(id)
          id.tr("-", "_").to_sym
        end

        private

        def unknown_message(value)
          message = "Unknown data classification #{value.inspect}; expected one of #{IDS.map { |id| ":#{symbol_for(id)}" }.join(', ')}"

          if RETIRED.include?(value.to_s.to_sym)
            "#{message}. #{value.inspect} is a retired data_security value, not a contract id; choose the id that describes the data"
          elsif (suggestion = suggest(value))
            "#{message}. Did you mean :#{suggestion}?"
          else
            message
          end
        end

        def suggest(value)
          defined?(::DidYouMean::SpellChecker) or return nil
          dictionary = IDS.map { |id| symbol_for(id).to_s }
          ::DidYouMean::SpellChecker.new(dictionary: dictionary).correct(value.to_s.tr("-", "_")).first
        end
      end
    end
  end
end
