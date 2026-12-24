# frozen_string_literal: true

module ActiveRecord
  module DataClassification
    module TableSpace
      class << self
        # Every table in the current database, sorted so that nothing downstream depends on the server's order.
        def all_tables
          @all_tables ||= connection.select_rows(
            "select distinct(TABLE_NAME) from information_schema.columns where TABLE_SCHEMA=#{connection.quote(schema)}"
          ).flatten.sort
        end

        def reset!
          @all_tables = nil
        end

        def connection
          ActiveRecord::Base.connection
        end

        def schema
          connection.config[:database]
        end
      end
    end
  end
end
