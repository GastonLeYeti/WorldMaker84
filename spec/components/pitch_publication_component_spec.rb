require "rails_helper"

# Developer tests of the pitch publication block: markup contract per state
# (the behaviour of the confirmation is checked in a real browser).
RSpec.describe PitchPublicationComponent, type: :component do
  let(:party) { Party.instantiate("id" => 7, "name" => "Les Brumes d'Ys", "status" => "ready") }

  def render_state(state, published_at: nil, publishable: true)
    render_inline(described_class.new(party: party, pitch: { state: state, published_at: published_at }, publishable: publishable))
  end

  it "offers « Publier » only when the pitch was never published" do
    expect(render_state("never_published").css("button").map { |b| b.text.squish }).to include("Publier")
  end

  it "offers « Republier » when the draft differs from the published version" do
    node = render_state("draft_differs", published_at: "2026-12-06T14:30:00Z")

    expect(node.css("button").map { |b| b.text.squish }).to include("Republier")
    expect(node.at_css("time").text).to eq("6 décembre 2026 à 14:30 (UTC)")
  end

  it "offers no control when published and up to date, nor when the viewer cannot publish" do
    expect(render_state("up_to_date", published_at: "2026-12-06T14:30:00Z").css("button, form")).to be_empty
    expect(render_state("never_published", publishable: false).css("button, form")).to be_empty
  end

  it "rejects an unknown state" do
    expect { render_state("withdrawn") }.to raise_error(KeyError)
  end
end
