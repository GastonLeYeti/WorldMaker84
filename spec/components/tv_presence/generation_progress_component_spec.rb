require "rails_helper"

RSpec.describe GenerationProgressComponent, type: :component do
  let(:batch) { described_class::Batch }
  let(:batches) do
    [ batch.new(key: :bible, status: :done), batch.new(key: :map, status: :failed, retry_path: "/retry/map"),
      batch.new(key: :population, status: :running) ]
  end

  it "lists the batches with their status written in words" do
    rows = render_inline(described_class.new(batches: batches)).css(".ds-generation__row")

    expect(rows.map { |row| row.at_css(".ds-generation__name").text }).to eq(%w[Bible Carte Peuplement])
    expect(rows.map { |row| row.at_css(".ds-status-badge").text }).to eq([ "Terminé", "Échec", "En cours" ])
  end

  it "offers « Relancer » on a failed batch only, as a POST form with a named button" do
    node = render_inline(described_class.new(batches: batches))
    forms = node.css("form")

    expect(forms.size).to eq(1)
    expect(forms.first["action"]).to eq("/retry/map")
    expect(forms.first["method"]).to eq("post")
    expect(forms.first.at_css("button").text.strip).to eq("Relancer")
    expect(forms.first.at_css("button")["aria-label"]).to eq("Relancer : Carte")
  end

  it "does not offer to relaunch a batch the server gave no path for" do
    node = render_inline(described_class.new(batches: [ batch.new(key: :map, status: :failed) ]))

    expect(node.css("button")).to be_empty
  end

  it "shows the empty state without batches" do
    expect(render_inline(described_class.new).at_css(".ds-state--empty").text).to include("Aucune génération en cours")
  end

  it "shows a skeleton while loading" do
    node = render_inline(described_class.new(state: :loading))

    expect(node.at_css(".ds-state--loading")["aria-busy"]).to eq("true")
  end

  it "shows an alert with « Réessayer » when the status cannot be read" do
    node = render_inline(described_class.new(state: :error, retry_url: "/again"))

    expect(node.at_css("[role=alert]")).not_to be_nil
    expect(node.at_css("a[href='/again']").text).to eq("Réessayer")
  end

  it "rejects an unknown batch, status or state" do
    expect { batch.new(key: :weapons, status: :done) }.to raise_error(ArgumentError)
    expect { batch.new(key: :map, status: :paused) }.to raise_error(ArgumentError)
    expect { described_class.new(state: :weird) }.to raise_error(ArgumentError)
  end
end
