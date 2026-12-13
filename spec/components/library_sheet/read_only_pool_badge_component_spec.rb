require "rails_helper"

RSpec.describe ReadOnlyPoolBadgeComponent, type: :component do
  it "says the pool is common and read-only, with a padlock" do
    node = render_inline(described_class.new)

    expect(node.text.squish).to eq("Pool commun · lecture seule")
    expect(node.at_css("svg.ds-icon")).not_to be_nil
  end
end
