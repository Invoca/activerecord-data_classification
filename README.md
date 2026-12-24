# ActiveRecord::DataClassification

TODO: Delete this and the text below, and describe your gem

Welcome to your new gem! In this directory, you'll find the files you need to be able to package up your Ruby library into a gem. Put your Ruby code in the file `lib/active_record/data_classification`. To experiment with that code, run `bin/console` for an interactive prompt.

## Installation

TODO: Replace `UPDATE_WITH_YOUR_GEM_NAME_PRIOR_TO_RELEASE_TO_RUBYGEMS_ORG` with your gem name right after releasing it to RubyGems.org. Please do not do it earlier due to security reasons. Alternatively, replace this section with instructions to install your gem from git if you don't plan to release to RubyGems.org.

Install the gem and add to the application's Gemfile by executing:

    $ bundle add UPDATE_WITH_YOUR_GEM_NAME_PRIOR_TO_RELEASE_TO_RUBYGEMS_ORG

If bundler is not being used to manage dependencies, install the gem by executing:

    $ gem install UPDATE_WITH_YOUR_GEM_NAME_PRIOR_TO_RELEASE_TO_RUBYGEMS_ORG

## Usage

Classify a model with one of the nine contract ids. The class-level id is a default; a field-level id wins.

```ruby
class Webhook < ApplicationRecord
  include ActiveRecord::DataClassification::ModelAnnotation

  data_classification :business

  declare_schema do
    string :url_template, limit: 1000, data_classification: :credential
  end
end
```

The ids are `infra-secret`, `credential`, `direct-identifier`, `indirect-identifier`, `protected`, `external-id`,
`internal-id`, `business` and `none`. Write them as symbols with underscores, or as the hyphenated string.

A column gets its id from the first of these that applies: its field-level tag, its structural role, the class
default, then `PENDING_CLASSIFICATION`. Configure the structural roles once, in one place:

```ruby
ActiveRecord::DataClassification.configure do |config|
  config.field_classification_defaults = {
    primary_key: :internal_id, belongs_to_foreign_key: :internal_id, polymorphic_type: :internal_id, sti_type: :internal_id,
    created_at: :business, updated_at: :business, lock_version: :business
  }
  config.classified_class_names = { "SomeGem::Model" => :direct_identifier } # classes the app cannot annotate itself
  config.load_models { Rails.application.eager_load! }
end

ActiveRecord::DataClassification::Report.rows # one Hash per column; .generate is the same as tab-separated text
```

A table with no model is reported with every column `PENDING_CLASSIFICATION`, unless it is in `config.ignored_tables`.

Upgrading from 0.1.x: `data_security` is now `data_classification` and takes the ids above, not `Public`, `Private` or
`Confidential`. A stale tag raises when the class loads.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/invoca/activerecord-data_classification.
