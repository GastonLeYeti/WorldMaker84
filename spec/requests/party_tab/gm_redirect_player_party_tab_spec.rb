require "rails_helper"

# Acceptance (ticket "Rediriger le MJ qui ouvre l'URL de l'onglet Partie du
# joueur vers son onglet Partie"). Client decision of 07/10/2026: the game
# master of a party who opens the URL of the player's Partie tab is redirected
# to their own Partie tab instead of getting a 404.
#
# The redirect only happens AFTER the scoped loading of the party: the game
# master of another table, a stranger and a visitor are treated as before.
RSpec.describe "Game master opening the player party tab", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create_party("Table Secrète R") }
  let(:other_party) { create_party("Table Autre R") }
  let(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:stranger) { create_account(3) }
  let(:other_table_gm) { create_account(4).tap { |account| join(other_party, account, gm_role) } }
  let(:player_path) { TabRegistry.find(:party, :player).path_for(party) }
  let(:gm_path) { TabRegistry.find(:party, :gm).path_for(party) }

  before { [ game_master, player, stranger, other_table_gm ] }

  def sign_in(account) = sign_in_via_form(email: account.email)

  def normalized_404
    [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]
  end

  it "the game master of another table gets a 404 identical to an unknown party, never a redirection" do
    sign_in(other_table_gm)
    get player_path
    foreign = normalized_404
    unknown_path = player_path.sub(party.to_param, SecureRandom.uuid)
    get unknown_path

    expect(foreign.first).to eq(404)
    expect(response).not_to be_redirect
    expect(normalized_404).to eq(foreign)
    expect(response.body).not_to include(party.name)
  end

  it "the game master of another table gets no Location header revealing the party" do
    sign_in(other_table_gm)
    get player_path

    expect(response.headers["Location"]).to be_nil
  end

  it "a stranger to the party still gets a 404 without the name or the members" do
    sign_in(stranger)
    get player_path

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(party.name)
    expect(response.body).not_to include(player.pseudo)
  end

  it "a visitor who is not signed in is still sent to the sign-in page" do
    get player_path

    expect(response).to redirect_to("/users/sign_in")
  end

  it "the game master is redirected exactly to the path read from TabRegistry.find(:party, :gm).path_for(party)" do
    sign_in(game_master)
    get player_path

    expect(gm_path).to be_present
    expect(response).to have_http_status(:redirect)
    expect(URI.parse(response.headers["Location"]).path).to eq(gm_path)
    expect(gm_path).not_to eq(player_path)
  end

  it "the redirection response carries neither the party name, nor the members, nor the role Joueur" do
    sign_in(game_master)
    get player_path

    expect(response).to have_http_status(:redirect)
    [ party.name, player.pseudo, player.readable_id, game_master.pseudo, "Joueur" ].each do |text|
      expect(response.body).not_to include(text)
    end
  end

  it "following the redirection gives 200 on the game master tab, without redirection loop" do
    sign_in(game_master)
    get player_path
    follow_redirect!

    expect(response).to have_http_status(:ok)
    expect(request.path).to eq(gm_path)
    expect(response.body).to include(party.name)
  end

  it "a player of the table still gets 200 with name, role Joueur and members, without redirection" do
    sign_in(player)
    get player_path
    text = Nokogiri::HTML(response.body).css("body").first.text.squish

    expect(response).to have_http_status(:ok)
    expect(text).to include(party.name, "Joueur", game_master.pseudo, player.pseudo)
  end

  it "a game master of another party who is a player of this table still gets 200, without redirection" do
    both = create_account(5).tap { |account| join(party, account, player_role) && join(create_party("Table Tierce R"), account, gm_role) }
    sign_in(both)
    get player_path

    expect(response).to have_http_status(:ok)
    expect(response.headers["Location"]).to be_nil
  end

  describe "documentation (docs/parcours-et-ecrans.md)" do
    let(:lines) { Rails.root.join("docs/parcours-et-ecrans.md").read.lines }
    let(:player_tab_lines) { lines.select { |line| line.include?("Onglet Partie (joueur)") } }

    it "states, in the present tense, that a game master opening the player tab is redirected to their Partie tab" do
      expect(player_tab_lines).not_to be_empty
      expect(player_tab_lines.join).to match(/MJ.*redirig|redirig.*MJ/i)
    end

    it "keeps no history wording in that description" do
      expect(player_tab_lines.join).not_to match(/auparavant|désormais|avant,|ancien|version précédente|404/i)
    end
  end
end
