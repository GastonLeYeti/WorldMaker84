# Core RSpec configuration, loaded for every spec through `.rspec`.
# Rails-specific setup lives in spec/rails_helper.rb.
RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups

  # Run only `focus: true` examples when some are tagged, everything otherwise.
  config.filter_run_when_matching :focus

  # Enables `--only-failures` and `--next-failure` (file ignored by git).
  config.example_status_persistence_file_path = "spec/examples.txt"

  config.disable_monkey_patching!

  config.default_formatter = "doc" if config.files_to_run.one?

  # Random order surfaces order dependencies; reproduce a run with `--seed`.
  config.order = :random
  Kernel.srand config.seed
end
