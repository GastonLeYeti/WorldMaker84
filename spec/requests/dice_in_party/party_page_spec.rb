require "rails_helper"
require "json"

# Acceptance (dice in the party, page side, criterion 3), checked on the Carte
# tab (TabRegistry entry `map`, any party shell page carries the same bar):
#
# Contract fixed for the developer:
# - the party bar (`header[data-party-bar]`) holds a `button[data-dice-open]`
#   whose text is "Dés" (key of fr.yml), for the game master and the players;
# - the page holds one `[data-island="dice"]` whose `data-island-props` is a
#   JSON object with `partyId` (id of the party of the URL, never of the
#   request) and `labels` (the `library_dice` texts of fr.yml, the popup ones
#   under `labels.popup`); nothing else personal: no e-mail, no history (the
#   island fetches GET /parties/:id/dice_rolls itself).
RSpec.describe "Dice entry point of a party page", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create_party("La Marche des Neuf Portes") }
  let!(:game_master) { create_account.tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account.tap { |account| join(party, account, player_role) } }

  def page_path = TabRegistry.find(:map, :gm)&.path_for(party) || raise("no map tab")

  def visit_as(account)
    reset!
    sign_in_via_form(email: account.email)
    get page_path
    Nokogiri::HTML(response.body)
  end

  def island(document) = document.at_css('[data-island="dice"]')

  %w[game_master player].each do |who|
    describe "for the #{who.tr('_', ' ')}" do
      let(:document) { visit_as(public_send(who)) }

      it "shows the « Dés » action in the party bar" do
        button = document.at_css("header[data-party-bar] button[data-dice-open]")

        expect(button).not_to be_nil
        expect(button.text.strip).to eq("Dés")
      end

      it "carries a single mount point of the dice island with the id of the party" do
        expect(document.css('[data-island="dice"]').size).to eq(1)
        props = JSON.parse(island(document)["data-island-props"])

        expect(props["partyId"]).to eq(party.id)
        expect(props["labels"]).to include("popup")
      end

      it "puts no e-mail address in the props nor in the page" do
        props = island(document)["data-island-props"]

        [ game_master, player ].each do |member|
          expect(props).not_to include(member.email)
          expect(response.body).not_to include(member.email)
        end
        expect(props).not_to match(/[\w.+-]+@[\w-]+\.[\w.]+/)
      end
    end
  end
end
