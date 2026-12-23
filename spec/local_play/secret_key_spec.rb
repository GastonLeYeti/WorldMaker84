require "spec_helper"
require "tmpdir"
require_relative "../../lib/local_play/secret_key"

RSpec.describe LocalPlay::SecretKey do
  around { |example| Dir.mktmpdir { |dir| @dir = dir; example.run } }

  let(:path) { File.join(@dir, "config", "local_play.key") }

  it "generates a long random key on the first start, readable by the owner only" do
    key = described_class.read_or_create(path)

    expect(key).to match(/\A\h{128}\z/)
    expect(File.read(path)).to eq(key)
    expect(File.stat(path).mode & 0o777).to eq(0o600)
  end

  it "reuses the stored key on the next starts" do
    first = described_class.read_or_create(path)

    expect(described_class.read_or_create(path)).to eq(first)
  end

  it "replaces a blank file by a new key" do
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "\n")

    expect(described_class.read_or_create(path)).to match(/\A\h{128}\z/)
  end

  it "lives in a path ignored by git" do
    root = File.expand_path("../..", __dir__)
    _output, status = Open3.capture2e("git", "check-ignore", "--quiet", described_class::RELATIVE_PATH, chdir: root)

    expect(status).to be_success
  end
end
