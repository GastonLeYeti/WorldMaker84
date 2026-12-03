require "rails_helper"

# Developer tests of the cancellation popup: markup contract (the behaviour of
# the popup in a browser is checked by hand).
RSpec.describe PartyCancellationComponent, type: :component do
  subject(:node) { render_inline(described_class.new(party: party)) }

  let(:party) { Party.instantiate("id" => 7, "name" => "Les Brumes d'Ys", "status" => "generating") }

  it "wires the dialog and the confirmation form to Stimulus" do
    expect(node.at_css("[data-controller='dialog party-cancel']")).not_to be_nil
    expect(node.at_css("button.ds-button--danger[data-action='dialog#open']").text.squish).to eq(I18n.t("parties.cancel.button"))
    expect(node.at_css("dialog.ds-popup[aria-modal='true'][aria-labelledby='party-cancel-title-7']")).not_to be_nil
  end

  it "gives the focus back to the opener when the dialog closes (Escape included)" do
    expect(node.at_css("dialog")["data-action"]).to eq("close->dialog#restoreFocus close->party-cancel#reset")
  end
end
