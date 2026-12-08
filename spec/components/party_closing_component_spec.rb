require "rails_helper"

# Developer tests of the closing popup and of the Archives history: markup
# contract (the behaviour of the popup in a browser is checked by hand).
RSpec.describe "Party closing and Archives components", type: :component do
  let(:party) { Party.instantiate("id" => 7, "name" => "Les Brumes d'Ys", "status" => "ready") }

  describe PartyClosingComponent do
    subject(:node) { render_inline(described_class.new(party: party)) }

    it "wires the dialog and the confirmation form to Stimulus" do
      expect(node.at_css("[data-controller='dialog party-close']")).not_to be_nil
      expect(node.at_css("button.ds-button--danger[data-action='dialog#open']").text.squish).to eq(I18n.t("parties.close.button"))
      expect(node.at_css("dialog.ds-popup[aria-modal='true'][aria-labelledby='party-close-title-7']")).not_to be_nil
    end

    it "gives the focus back to the opener and resets the form when the dialog closes (Escape included)" do
      expect(node.at_css("dialog")["data-action"]).to eq("close->dialog#restoreFocus close->party-close#reset")
    end

    it "keeps the live region tied to the input" do
      input = node.at_css("input[name=name_confirmation]")

      expect(input["aria-describedby"]).to include(node.at_css("[role=alert]")["id"])
      expect(node.at_css("label[for='#{input['id']}']").text).to include(party.name)
    end
  end

  describe ArchivesComponent do
    it "lists the closed parties with the role of the user and the closing date" do
      closed = Party.instantiate("id" => 1, "name" => "Archive", "status" => "ready", "closed_at" => Time.utc(2026, 9, 1))
      node = render_inline(described_class.new(parties: [ closed ], roles: { 1 => "player" }))

      expect(node.at_css("section[aria-labelledby='archives-title'] h2#archives-title").text).to eq("Archives")
      expect(node.text).to include("Archive", I18n.t("party_roles.player"), "Fermée le 01/09/2026")
      expect(node.css("form, button, input, a")).to be_empty
    end

    it "says so when there is no archive" do
      node = render_inline(described_class.new(parties: [], roles: {}))

      expect(node.text).to include(I18n.t("archives.empty"))
    end
  end
end
