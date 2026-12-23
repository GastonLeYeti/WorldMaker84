require "rails_helper"

# « Joueurs et invitations » block of the game master's Partie tab: what the
# page hands to the island. The island itself is covered by
# app/frontend/components/partyGuests/PartyGuestsBlock.test.jsx.
RSpec.describe "Partie tab: the « Joueurs et invitations » block", type: :request do
  include AccountsHelpers
  include PartyInvitationHelpers

  let(:party) { create(:party, :ready) }
  let!(:game_master) { gm_of(party) }

  def props
    get gm_party_tab_path(party)
    JSON.parse(Nokogiri::HTML(response.body).at_css('[data-island="party-guests"]')["data-island-props"])
  end

  def shown(account) = { "pseudo" => account.pseudo, "readable_id" => account.readable_id }

  before { sign_in_through_form(game_master) }

  it "hands the prepared list and the pending invitations as pseudo and readable identifier, without any e-mail address" do
    prepared, invitee, player = create(:user), create(:user), player_of(party)
    party.prepared_invitees.create!(user: prepared)
    invitation = create(:party_invitation, party: party, creator: game_master, invited_user: invitee)

    expect(props).to include("prepared" => [ shown(prepared) ], "pending" => [ shown(invitee).merge("id" => invitation.id) ],
                             "players" => { "count" => 1, "max" => 10 }, "closed" => false)
    [ prepared, invitee, player, game_master ].each { |account| expect(response.body).not_to include(account.email) }
  end

  it "leaves out the answered or revoked invitations, those of another party, and the deleted accounts" do
    %w[accepted declined revoked].each { |state| create(:party_invitation, party: party, creator: game_master, state: state) }
    create(:party_invitation, party: party, creator: game_master, invited_user: create(:user, deleted_at: Time.current))
    other_party = create(:party)
    create(:party_invitation, party: other_party, creator: gm_of(other_party))

    expect(props["pending"]).to eq([])
  end

  it "never writes the party code in the page (read through its own route)" do
    code = create(:party_invitation, :code, party: party, creator: game_master)

    expect(props["pending"]).to eq([])
    expect(response.body).not_to include(code.code)
  end

  it "counts the players only, up to a full table" do
    PartyMembership::MAX_PLAYERS.times { player_of(party) }
    create(:party_invitation, party: party, creator: game_master)

    expect(props["players"]).to eq("count" => 10, "max" => 10)
  end

  it "tells the island that a closed party is read-only" do
    party.update!(closed_at: Time.current)

    expect(props["closed"]).to be(true)
  end

  it "takes the labels from fr.yml" do
    expect(props["labels"]).to eq(I18n.t("gm_party_tabs.show.players", locale: :fr).stringify_keys)
  end
end
