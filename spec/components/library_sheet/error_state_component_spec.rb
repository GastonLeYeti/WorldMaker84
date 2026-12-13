require "rails_helper"

RSpec.describe ErrorStateComponent, type: :component do
  it "is an alert with its message and a retry link" do
    node = render_inline(described_class.new(retry_url: "/retry")).at_css(".ds-state--error")

    expect(node["role"]).to eq("alert")
    expect(node.text).to include("Une erreur est survenue")
    expect(node.at_css("a[href='/retry']").text).to eq("Réessayer")
  end

  it "falls back to a retry button when no address is given" do
    expect(render_inline(described_class.new).at_css("button").text).to eq("Réessayer")
  end
end
