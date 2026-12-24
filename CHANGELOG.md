# CHANGELOG for `activerecord-data_classification`

Inspired by [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

Note: this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - Unreleased

This release is a hard rename with no compatibility shim. `data_security` and its `Public`, `Private` and
`Confidential` values are gone; a stale tag fails when the class loads, with a message that names the rename.

### Changed

- `data_security` is renamed to `data_classification` and takes the nine contract ids: `infra-secret`, `credential`,
  `direct-identifier`, `indirect-identifier`, `protected`, `external-id`, `internal-id`, `business` and `none`
  (`:direct_identifier`, `:"direct-identifier"` and `"direct-identifier"` are all accepted). The field-level option is
  renamed the same way.
- A class-level `data_classification` is now only a default for the class's columns. Precedence for a column is: its
  field-level tag, then its structural role, then the class default, then `PENDING_CLASSIFICATION`. Before, the class tag
  beat the field tag.
- `confidential_class_names` (an Array) is replaced by `classified_class_names`, a Hash of class name to contract id.
- A table whose class default is in the Confidential or TopSecret tier is still marked `Truncated`. A table whose class
  default is below Confidential is not.
- Models that share a table (STI) with different class defaults raise `ConfigurationError` instead of taking whichever
  `ObjectSpace` listed first.
- A table with no model is no longer an error. It is reported as a table-only entry with every column
  `PENDING_CLASSIFICATION`. `ignored_tables` still leaves model-less tables out of the report.
- The report is deterministic: tables, models and columns are sorted, and two processes that load the models in
  different orders produce identical bytes. Anonymous classes are not reported.
- The report CSV has a ninth column, `Classification`, holding the contract id.

### Added

- `config.field_classification_defaults`, a Hash from structural role to contract id, validated when it is set. The roles
  are `primary_key`, `belongs_to_foreign_key`, `polymorphic_type`, `sti_type`, `created_at`, `updated_at` and
  `lock_version`. The gem has no built-in ids; a role with no configured id falls through to the class default.
- Declare-time validation of the field option: an unknown id and a misspelled option key (`data_clasification:`) raise
  when the model class loads, with a did-you-mean.
- `ActiveRecord::DataClassification::Report.rows`, the classified columns as data.
- `ActiveRecord::DataClassification::Levels`, the nine ids and their InfoSec tiers.

## [0.1.0] - 2023-10-23

- Initial release
