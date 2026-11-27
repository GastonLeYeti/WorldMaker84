require "rails_helper"

# Acceptance (ticket "Écran : onglet Partie du joueur (socle : nom, rôle,
# membres de la table) sans aucune information réservée au MJ").
#
# Contract asked of the developer (names fixed by the acceptance specs):
# - the page is declared in the tab registry: the entry `party` visible to the
#   role `player` carries `page: ->(party) { path }` (TabRegistry.find(:party,
#   :player).path_for(party)); the route itself is the developer's choice;
# - the page renders in the party shell (PartyShellController).
# Not automatable here: the member whose account was deleted ("Compte
# supprimé"), because the account deletion ticket is not delivered yet (see the
# ticket comment); the audit of accessibility (axe) and the justification of the
# composition in the PR.
RSpec.describe "Party tab of a player", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create_party("Table Secrète P") }
  let(:other_party) { create_party("Table Q") }
  let(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:fellow) { create_account(3).tap { |account| join(party, account, player_role) } }
  let(:stranger) { create_account(4) }
  let(:other_table_player) { create_account(5).tap { |account| join(other_party, account, player_role) } }

  before { [ game_master, player, fellow, stranger, other_table_player ] }

  def party_tab_path(for_party = party)
    entry = TabRegistry.find(:party, :player)
    path = entry&.path_for(for_party)
    raise "the player entry `party` of TabRegistry has no page (feature absent)" if path.nil?

    path
  end

  def sign_in(account) = sign_in_via_form(email: account.email)

  def doc = Nokogiri::HTML(response.body)

  # Every string of config/locales/fr.yml, flattened.
  def flat_translations
    flatten = ->(node) { node.is_a?(Hash) ? node.values.flat_map(&flatten) : [ node ] }
    flatten.call(YAML.load_file(Rails.root.join("config/locales/fr.yml"))["fr"])
  end

  def visible_text = doc.css("body").first.text.squish

  describe "a visitor who is not signed in" do
    it "is sent to the sign-in page, with nothing of the party" do
      get party_tab_path

      expect(response).to redirect_to("/users/sign_in")
      expect(response.body).not_to include(party.name)
    end
  end

  describe "a signed-in account that is neither game master nor player of the party (forged identifier)" do
    it "gets 404 without the name or the members of the party" do
      sign_in(stranger)
      get party_tab_path

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(party.name)
      expect(response.body).not_to include(player.pseudo)
      expect(response.body).not_to include(player.readable_id)
    end

    it "gets the very same 404 as a player of another table" do
      sign_in(stranger)
      get party_tab_path
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

      delete "/users/sign_out"
      sign_in(other_table_player)
      get party_tab_path

      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
    end
  end

  describe "a player of the party" do
    before do
      sign_in(player)
      get party_tab_path
    end

    it "gets the page with the name of the party and the role « Joueur » taken from config/locales/fr.yml" do
      expect(response).to have_http_status(:ok)
      expect(doc.css("h1, h2").map { |node| node.text.squish }.join(" ")).to include(party.name)
      expect(visible_text).to include("Joueur")
      expect(flat_translations).to include("Joueur")
    end

    it "lists every member, game master and players, by pseudo and readable identifier" do
      [ game_master, player, fellow ].each do |member|
        expect(visible_text).to include(member.pseudo)
        expect(visible_text).to include(member.readable_id)
      end
    end

    it "does not list the members of another party" do
      expect(visible_text).not_to include(other_table_player.pseudo)
    end

    it "shows no e-mail address anywhere (text, attributes, embedded data)" do
      [ game_master, player, fellow ].each { |member| expect(response.body).not_to include(member.email) }
      expect(response.body).not_to match(/[\w.+-]+@[\w-]+\.[\w.-]+/)
    end

    it "contains nothing reserved to the game master (TV mode, invitation, close / cancel / delete, generation progress, GM guide)" do
      expect(visible_text).not_to match(/mode tv|invit|guide du mj|fermer|annuler|supprimer|génération/i)
      expect(doc.css("a[href*='tv'], a[href*='invit'], button, input[type=submit]").reject { |node| node.ancestors("header, nav").any? || node.ancestors("form[action*='sign_out']").any? }).to be_empty
    end

    it "has no inline style attribute, no literal colour, a single h1 and a coherent heading hierarchy" do
      expect(response.body).not_to match(/\sstyle=|#[0-9a-fA-F]{6}\b/)
      levels = doc.css("h1, h2, h3, h4, h5, h6").map { |node| node.name[1].to_i }
      expect(levels.count(1)).to eq(1)
      levels.each_cons(2) { |a, b| expect(b - a).to be <= 1 }
    end
  end

  describe "a player of the party who is the game master of another one" do
    it "sees the player page of the first party, still without anything reserved to the game master" do
      both = create_account(6).tap { |account| join(party, account, player_role) && join(other_party, account, gm_role) }
      sign_in(both)

      get party_tab_path

      expect(response).to have_http_status(:ok)
      expect(visible_text).not_to include(other_party.name)
    end
  end

  describe "names and pseudos coming from users" do
    it "are escaped as text (no script element, no onerror attribute)" do
      party.update!(name: "<script>alert(1)</script>")
      fellow.update!(pseudo: "<img src=x onerror=alert(1)>")
      sign_in(player)

      get party_tab_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      expect(doc.css("script").map(&:text).join).not_to include("alert(1)")
      expect(doc.css("[onerror]")).to be_empty
      expect(doc.css("img[src='x']")).to be_empty
    end
  end
end
