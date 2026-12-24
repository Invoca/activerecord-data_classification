# frozen_string_literal: true

# A real ActiveRecord and a real declare_schema over the nulldb adapter: no database server, no Rails application.
require 'active_record'
require 'nulldb'

ActiveRecord::Base.establish_connection(adapter: :nulldb)
ActiveRecord::Schema.verbose = false
# rubocop:disable Metrics/BlockLength
ActiveRecord::Schema.define do
  create_table :people do |t|
    t.string :email
    t.string :nickname
    t.string :notes
    t.integer :team_id
    t.string :type
    t.string :owner_type
    t.integer :owner_id
    t.integer :lock_version
    t.text :aggregate_storage
    t.timestamps null: true
  end

  create_table :teams do |t|
    t.string :name
    t.integer :lock_version
    t.timestamps null: true
  end

  create_table :untagged_things do |t|
    t.string :label
    t.timestamps null: true
  end

  create_table :reported_things do |t|
    t.string :label
    t.string :secret
    t.integer :team_id
    t.integer :lock_version
    t.timestamps null: true
  end

  # No model has this table, and no configuration ignores it.
  create_table :calls_in_progress_current_calls do |t|
    t.integer :call_id
    t.string :state
  end

  # No model has this table, and the default configuration ignores it.
  create_table :schema_migrations, id: false do |t|
    t.string :version
  end
end
# rubocop:enable Metrics/BlockLength

require 'declare_schema'
# declare_schema reads Rails.application for this one default, and there is no Rails application here.
DeclareSchema.singleton_class.define_method(:default_generated_primary_key_type) { :bigint }
DeclareSchema.default_string_limit = 255
DeclareSchema.default_schema do
  timestamps(null: true)
  optimistic_lock
end
