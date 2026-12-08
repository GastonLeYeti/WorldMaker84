# Runs an example group inside the current RSpec process and returns its
# examples, so that a spec can assert how shared examples behave against a
# route that is deliberately vulnerable ("a nested RSpec run whose failure is
# expected"). The nested group never reaches the outer report.
module NestedRspec
  Outcome = Struct.new(:examples) do
    def passed = examples.select { |example| example.execution_result.status == :passed }
    def failed = examples.select { |example| example.execution_result.status == :failed }
    def descriptions(list) = list.map(&:full_description)
  end

  # `metadata` is merged into the group metadata (type: :request by default).
  def run_nested_group(description = "nested run", metadata = { type: :request }, &block)
    group = RSpec::Core::ExampleGroup.describe(description, **metadata, &block)
    reporter = RSpec::Core::Reporter.new(RSpec.configuration)
    group.run(reporter)
    Outcome.new(group.descendants.flat_map(&:examples))
  ensure
    RSpec.world.example_groups.delete(group)
  end
end

RSpec.configure { |config| config.include NestedRspec }
