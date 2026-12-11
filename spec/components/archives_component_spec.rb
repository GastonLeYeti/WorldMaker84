require "rails_helper"

# Developer tests of the Archives history: markup
# contract (the behaviour of the popup in a browser is checked by hand).
RSpec.describe "Archives component", type: :component do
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
