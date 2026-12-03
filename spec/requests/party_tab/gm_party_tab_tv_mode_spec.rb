require "rails_helper"
require "json"

# Acceptance (Trello 6o9QL8xs "Écran : bloc « Mode TV » de l'onglet Partie"),
# server side: what the Partie tab hands to the TV mode island. The island
# itself is covered by app/frontend/components/TvModeBlock.test.jsx (Vitest).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - the game master's Partie tab (TabRegistry.find(:party, :gm)) holds exactly
#   one `[data-island="tv-mode"]` element, wherever the developer places it
#   (placement justified in the PR). Its `data-island-props` JSON carries
#   `partyId` (the id of the party) and `labels`, nothing about the link: the
#   island reads the state through GET /parties/:party_id/tv_link. The props
#   never carry a URL, a secret, a digest or a deadline;
# - `labels` come from config/locales/fr.yml with the keys: title, open, copy,
#   copied, open_screen, cut, regenerate, active, expires, confirm_cut,
#   confirm_regenerate, confirm, cancel, error, ending_soon, extend_yes,
#   extend_no (texts below);
# - no other page gets the island: a player's Partie tab holds nothing of the
#   TV mode.
RSpec.describe "Partie tab: the TV mode block handed to the island", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:label_keys) do
    %w[title open copy copied open_screen cut regenerate active expires confirm_cut confirm_regenerate
       confirm cancel error ending_soon extend_yes extend_no]
  end

  let(:exact_labels) do
    {
      "open" => "Ouvrir le mode TV",
      "copy" => "Copier le lien",
      "open_screen" => "Ouvrir l'écran TV",
      "cut" => "Couper le mode TV",
      "regenerate" => "Régénérer le lien",
      "ending_soon" => "Le mode TV va prendre fin dans 1 h, voulez-vous le prolonger ?",
      "extend_yes" => "Oui",
      "extend_no" => "Non"
    }
  end

  # Anything of the TV mode a player must never receive.
  def tv_markers = %r{tv-mode|tv_link|TvChannel|mode TV|écran TV|/tv/}i

  let(:party) { create(:party, :ready, name: "Les Brumes d'Ys") }
  let(:other_party) { create(:party, :ready, name: "Table voisine") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:other_game_master) { create_account(3).tap { |account| join(other_party, account, gm_role) } }

  def tab_path(role, for_party = party)
    path = TabRegistry.find(:party, role)&.path_for(for_party)
    raise "the entry `party` of TabRegistry has no page for #{role}" if path.nil?

    path
  end

  # A fresh session per account: Devise keeps a signed-in session otherwise.
  def visit_as(account, path)
    reset!
    sign_in_via_form(email: account.email)
    get path
  end

  def document = Nokogiri::HTML(response.body)

  def island
    elements = document.css('[data-island="tv-mode"]')
    raise "expected one [data-island=\"tv-mode\"] element, found #{elements.size}" unless elements.size == 1

    elements.first
  end

  def island_props = JSON.parse(island["data-island-props"].to_s)

  def flat_translations
    flatten = ->(node) { node.is_a?(Hash) ? node.values.flat_map(&flatten) : [ node ] }
    flatten.call(YAML.load_file(Rails.root.join("config/locales/fr.yml"))["fr"])
  end

  describe "criterion 1: Étant donné un joueur (non MJ) de la partie P, puis le MJ d'une autre partie Q / Quand " \
           "chacun affiche l'onglet Partie de P / Alors aucun élément du mode TV (bouton, lien, échéance, alerte) " \
           "n'est présent dans le HTML rendu pour le joueur, et le MJ de Q ne peut pas afficher l'onglet Partie de P (404)" do
    before { TvLinkLifecycle.new(party).open }

    it "renders the player's Partie tab of P with no element of the TV mode, even with an active link" do
      visit_as(player, tab_path(:player))

      expect(response).to have_http_status(:ok)
      expect(document.css('[data-island="tv-mode"]')).to be_empty
      expect(response.body).not_to match(tv_markers)
    end

    it "answers 404 to the player of P who forges the game master's Partie tab, with no TV block" do
      visit_as(player, tab_path(:gm))

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to match(tv_markers)
    end

    it "answers 404 to the game master of Q on the game master's Partie tab of P, with no TV block" do
      visit_as(other_game_master, tab_path(:gm))

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to match(tv_markers)
    end

    it "hands the game master of Q the island of Q only, never the id of P" do
      visit_as(other_game_master, tab_path(:gm, other_party))

      expect(response).to have_http_status(:ok)
      expect(island_props["partyId"]).to eq(other_party.id)
    end
  end

  describe "criterion 2 (server side): the game master's Partie tab mounts the TV island, whose state is read " \
           "by GET …/tv_link and never shows a link nor a secret after reloading; no short code anywhere" do
    it "mounts exactly one TV mode island for the game master of P, with the id of P" do
      visit_as(game_master, tab_path(:gm))

      expect(response).to have_http_status(:ok)
      expect(island_props["partyId"]).to eq(party.id)
    end

    it "hands no URL, secret, digest nor deadline in the page when a link is already active" do
      result = TvLinkLifecycle.new(party).open
      visit_as(game_master, tab_path(:gm))

      expect(island_props.keys).to contain_exactly("partyId", "labels")
      expect(response.body).not_to include(result.secret)
      expect(response.body).not_to include(TvLink.find(result.link.id).secret_digest)
      expect(response.body).not_to include("/tv/")
      expect(response.body).not_to include(result.link.expires_at.utc.iso8601)
    end

    it "shows no pairing code nor pairing field (the short code planks are obsolete)" do
      visit_as(game_master, tab_path(:gm))

      expect(response.body).not_to match(/appairage|code d['’]appariement|pairing/i)
      expect(island_props["labels"].values.join(" ")).not_to match(/code|appairage/i)
    end
  end

  describe "criterion 6 (server side): Étant donné le bloc « Mode TV » … / Alors tous les textes proviennent de " \
           "config/locales/fr.yml, et aucun attribut style= n'est utilisé" do
    before { visit_as(game_master, tab_path(:gm)) }

    it "hands every label of the block, each one taken from config/locales/fr.yml" do
      labels = island_props["labels"]

      expect(labels.keys).to include(*label_keys)
      label_keys.each do |key|
        expect(labels[key]).to be_present, "label #{key} is empty"
        expect(flat_translations).to include(labels[key]), "label #{key} is not in config/locales/fr.yml"
      end
    end

    it "uses the texts of the ticket for the controls and the extension alert" do
      exact_labels.each { |key, text| expect(island_props.dig("labels", key)).to eq(text) }
    end

    it "carries no inline style on the island container" do
      expect(island["style"]).to be_nil
    end
  end
end
