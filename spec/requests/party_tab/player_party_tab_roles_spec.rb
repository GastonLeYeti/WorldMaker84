require "rails_helper"

# Complements the acceptance specs of the player party tab:
# the rows say who is the game master and who is the signed-in user. The game
# master of the party is redirected to their own tab (see
# gm_redirect_player_party_tab_spec.rb).
RSpec.describe "Party tab of a player: roles", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create_party("Table Rôles") }
  let(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:path) { TabRegistry.find(:party, :player).path_for(party) }

  before { [ game_master, player ] }

  it "marks the game master and the signed-in player in the members list" do
    sign_in_via_form(email: player.email)

    get path
    rows = Nokogiri::HTML(response.body).css("li.ds-list-row").map { |row| row.text.squish }

    expect(rows.first).to include(game_master.pseudo, "MJ")
    expect(rows.first).not_to include("Vous")
    expect(rows.last).to include(player.pseudo, "Joueur", "Vous")
  end
end
