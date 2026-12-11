require "rails_helper"

# Acceptance (ticket "Écran : onglet Partie du MJ (socle : nom, statut de
# génération, membres) qui accueille les blocs de gestion de la partie").
#
# Contract asked of the developer (names fixed by the acceptance specs):
# - the page is declared in the tab registry: the entry `party` visible to the
#   role `gm` carries `page: ->(party) { path }`
#   (TabRegistry.find(:party, :gm).path_for(party)); the route itself is the
#   developer's choice, and differs from the player's page;
# - the page renders in the party shell (PartyShellController, active tab
#   `party`), is reserved to the game master of the party (any other role or
#   account is answered like an unknown party: 404);
# - the status of the party is shown in a status badge (`.ds-status-badge`)
#   whose text is the French label of fr.yml (En génération / Prête / Échec);
# - the empty sections that will host the blocks of the other tickets carry
#   `data-party-section` with the names: generation, players, tv_mode,
#   sessions, sensitive_actions.
# - the only control the screen may hold besides the shell is the access to
#   the pitch edition (Trello LFQK3WKP): a link or a GET form targeting
#   `/parties/:party_id/pitch/edit`, wherever the developer places it.
# Not automatable here: the contrast of the texts (4.5:1), the visible focus
# and the audit axe (to run on the page, captures in the PR), the justification
# of the composition in the PR, the "Compte supprimé" member (account deletion
# not delivered yet).
RSpec.describe "Party tab of the game master", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyGenerationStatusHelpers

  let(:party) { create_party("Table Secrète MJ") }
  let(:other_party) { create_party("Table Q") }
  let(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:fellow) { create_account(3).tap { |account| join(party, account, player_role) } }
  let(:stranger) { create_account(4) }
  let(:other_table_player) { create_account(5).tap { |account| join(other_party, account, player_role) } }

  let(:section_names) { %w[generation players tv_mode sessions sensitive_actions] }

  before { [ game_master, player, fellow, stranger, other_table_player ] }

  def gm_tab_path(for_party = party)
    path = TabRegistry.find(:party, :gm)&.path_for(for_party)
    raise "the game master entry `party` of TabRegistry has no page (feature absent)" if path.nil?

    path
  end

  def sign_in(account) = sign_in_via_form(email: account.email)

  def doc = Nokogiri::HTML(response.body)

  def visible_text = doc.css("body").first.text.squish

  def flat_translations
    flatten = ->(node) { node.is_a?(Hash) ? node.values.flat_map(&flatten) : [ node ] }
    flatten.call(YAML.load_file(Rails.root.join("config/locales/fr.yml"))["fr"])
  end

  def set_status(name)
    Party.where(id: party.id).update_all(status: Party.statuses.fetch(status_key(name)))
  end

  def without_csrf(body) = body.gsub(/csrf-token" content="[^"]+"/, "")

  def pitch_edit_path = "/parties/#{party.id}/pitch/edit"

  # The cancellation of a party being generated (ticket "Écran : bouton
  # « Annuler la partie »") is the only sensitive action of the default
  # (generating) party: its trigger, its popup and their content are left out
  # of the "no other control" checks, and the specs of that ticket cover them.
  def cancellation_part?(node)
    return true if node.matches?("form[action$='/cancel']") || node.ancestors("form[action$='/cancel']").any?
    return true if node.ancestors("dialog, [role=dialog]").any? { |dialog| dialog.at_css("form[action$='/cancel']") }

    [ node.text, node["aria-label"] ].compact.join(" ").match?(/annuler la partie/i)
  end

  # The publication control of the pitch (its own ticket and spec,
  # spec/requests/party_tab/gm_party_tab_pitch_publication_spec.rb): the POST
  # form to the publication action and the buttons it holds.
  def publication_part?(node)
    node.matches?("form[action$='/pitch/publish']") || node.ancestors("form[action$='/pitch/publish']").any?
  end

  # Visible text of the page once the cancellation section is removed.
  def visible_text_without_cancellation
    copy = doc
    copy.css("[data-party-section='sensitive_actions']").each { |section| section.remove if section.at_css("form[action$='/cancel']") }
    copy.css("body").first.text.squish
  end

  # The access to the pitch edition (Trello LFQK3WKP), the only control allowed
  # on the screen besides the shell: a link to the edit page, or a GET form
  # targeting it together with its submit button.
  def pitch_access?(node)
    access = node.matches?("a[href], form[action]") ? node : node.ancestors("form[action]").first
    return false if access.nil?

    target = URI.parse(access["href"] || access["action"]).path
    target == pitch_edit_path && (access.name == "a" || access["method"].to_s.downcase.in?([ "", "get" ]))
  end

  it "declares a page for the game master without taking the player's one" do
    expect(gm_tab_path).to be_present
    expect(gm_tab_path).not_to eq(TabRegistry.find(:party, :player).path_for(party))
  end

  describe "a visitor who is not signed in" do
    it "is sent to the sign-in page, with nothing of the party" do
      get gm_tab_path

      expect(response).to redirect_to("/users/sign_in")
      expect(response.body).not_to include(party.name)
    end
  end

  describe "an account that is neither game master nor player of the party (forged identifier)" do
    it "gets 404 without the name, the status or the members of the party" do
      sign_in(stranger)
      get gm_tab_path

      expect(response).to have_http_status(:not_found)
      [ party.name, player.pseudo, player.readable_id, game_master.pseudo, "En génération" ].each do |leak|
        expect(response.body).not_to include(leak)
      end
    end

    it "gets the very same 404 as a player of another table and as an unknown party" do
      sign_in(stranger)
      get gm_tab_path
      foreign = [ response.status, without_csrf(response.body) ]

      delete "/users/sign_out"
      sign_in(other_table_player)
      get gm_tab_path
      expect([ response.status, without_csrf(response.body) ]).to eq(foreign)

      get "/parties/987654321/#{gm_tab_path.split('/').last}"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "a player of the party (not the game master)" do
    before do
      sign_in(player)
      get gm_tab_path
    end

    it "is refused by the authorization" do
      expect(response).to have_http_status(:not_found)
    end

    it "receives nothing of the game master screen: no section, no member, no detailed status, no name" do
      expect(response.body).not_to include(party.name)
      expect(response.body).not_to include(fellow.pseudo)
      expect(response.body).not_to include(fellow.readable_id)
      expect(response.body).not_to include("data-party-section")
      expect(response.body).not_to include("ds-status-badge")
    end
  end

  describe "the game master of another party who is a player here" do
    it "is refused on this party's game master page" do
      both = create_account(6).tap { |account| join(party, account, player_role) && join(other_party, account, gm_role) }
      sign_in(both)

      get gm_tab_path

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(party.name)
    end
  end

  describe "the game master of the party" do
    before do
      sign_in(game_master)
      get gm_tab_path
    end

    it "gets the page in the shell, with the name of the party as the main title and the party tab active" do
      expect(response).to have_http_status(:ok)
      expect(doc.css("h1").map { |node| node.text.squish }).to eq([ party.name ])
      expect(doc.css("nav.ds-tab-rail a[aria-current='page']").map { |node| node["data-tab-key"] }).to eq([ "party" ])
    end

    it "lists every member by pseudo and readable identifier, the game master with the role « MJ »" do
      [ game_master, player, fellow ].each do |member|
        expect(visible_text).to include(member.pseudo)
        expect(visible_text).to include(member.readable_id)
      end
      expect(visible_text).to include("MJ")
      expect(flat_translations).to include("MJ")
    end

    it "does not list the members of another party" do
      expect(visible_text).not_to include(other_table_player.pseudo)
    end

    it "shows no e-mail address anywhere (text, attributes, embedded data)" do
      [ game_master, player, fellow, stranger, other_table_player ].each { |account| expect(response.body).not_to include(account.email) }
      expect(response.body).not_to match(/[\w.+-]+@[\w-]+\.[\w.-]+/)
    end
  end

  describe "the generation status shown to the game master" do
    %i[generating ready failed].each do |name|
      it "shows the party name and the label « #{PartyGenerationStatusHelpers::EXPECTED_LABELS.fetch(name)} » in a status badge, and no other status label" do
        set_status(name)
        sign_in(game_master)

        get gm_tab_path

        badges = doc.css(".ds-status-badge").map { |node| node.text.squish }
        expect(badges).to eq([ PartyGenerationStatusHelpers::EXPECTED_LABELS.fetch(name) ])
        expect(doc.css("h1").map { |node| node.text.squish }).to eq([ party.name ])
        expect(flat_translations).to include(PartyGenerationStatusHelpers::EXPECTED_LABELS.fetch(name))
      end
    end

    it "is never deduced from a request parameter" do
      set_status(:generating)
      sign_in(game_master)

      get gm_tab_path, params: { status: "ready", party: { status: "failed" } }

      expect(doc.css(".ds-status-badge").map { |node| node.text.squish }).to eq([ "En génération" ])
    end
  end

  describe "the structure of the screen" do
    before do
      sign_in(game_master)
      get gm_tab_path
    end

    it "provides the named sections that will host the other blocks, without any fake content in them" do
      names = doc.css("[data-party-section]").map { |node| node["data-party-section"] }

      expect(names).to include(*section_names)
      section_names.each do |name|
        section = doc.at_css("[data-party-section='#{name}']")
        controls = section.css("a, button, input, select, textarea, form").reject { |node| pitch_access?(node) || cancellation_part?(node) || publication_part?(node) }
        expect(controls).to be_empty, "the section #{name} holds a control"
      end
    end

    # The TV mode block is delivered by its own ticket (Trello 6o9QL8xs) and
    # covered by spec/requests/party_tab/gm_party_tab_tv_mode_spec.rb.
    it "offers no button, link or form for sessions, invitations, closing or deleting (cancelling aside)" do
      expect(visible_text_without_cancellation).not_to match(/séance|inviter|invitation|fermer|annuler|supprimer|relancer/i)
      controls = doc.css("a, button, input[type=submit], form").reject do |node|
        node.ancestors("header, nav").any? || node.ancestors("form[action*='sign_out']").any? ||
          node.matches?("form[action*='sign_out']") || pitch_access?(node) || cancellation_part?(node) || publication_part?(node)
      end
      expect(controls).to be_empty, "unexpected controls: #{controls.map { |node| node.to_html[0, 80] }.join(' | ')}"
    end

    it "offers the access to the pitch edition, and it is the only new control (Trello LFQK3WKP)" do
      accesses = doc.css("a[href], form[action]").select { |node| pitch_access?(node) }

      expect(accesses.size).to eq(1)
    end
  end

  describe "names and pseudos coming from users" do
    it "are escaped as text (no script element, no onerror attribute)" do
      party.update!(name: "<script>alert(1)</script>")
      fellow.update!(pseudo: "<img src=x onerror=alert(1)>")
      sign_in(game_master)

      get gm_tab_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      expect(doc.css("script").map(&:text).join).not_to include("alert(1)")
      expect(doc.css("[onerror]")).to be_empty
      expect(doc.css("img[src='x']")).to be_empty
    end
  end

  describe "design system and accessibility (what the server renders)" do
    %i[generating ready failed].each do |name|
      it "uses no inline style and no literal colour, a single h1 and a coherent heading hierarchy (#{name})" do
        set_status(name)
        sign_in(game_master)

        get gm_tab_path

        expect(response.body).not_to match(/\sstyle=|#[0-9a-fA-F]{6}\b/)
        levels = doc.css("h1, h2, h3, h4, h5, h6").map { |node| node.name[1].to_i }
        expect(levels.count(1)).to eq(1)
        levels.each_cons(2) { |a, b| expect(b - a).to be <= 1 }
      end
    end

    it "gives every control (outside the shell) an accessible name" do
      sign_in(game_master)

      get gm_tab_path

      doc.css("main a, main button, main input:not([type=hidden])").each do |node|
        name = node["aria-label"].to_s.strip.presence || node.text.squish.presence || node["title"].to_s.presence
        expect(name).to be_present, "control without accessible name: #{node.to_html[0, 80]}"
      end
    end

    it "takes its static texts from config/locales/fr.yml (no hard-coded sentence in the view)" do
      sign_in(game_master)

      get gm_tab_path

      templates = Dir[Rails.root.join("app/{views,components}/**/*.erb").to_s].select { |file| File.read(file).include?("data-party-section") }
      templates.each do |file|
        literal = File.read(file).gsub(/<%.*?%>/m, "").gsub(/<[^>]+>/m, " ").scan(/[[:alpha:]]{4,}/)
        expect(literal).to be_empty, "hard-coded text in #{file}: #{literal.first(5).join(', ')}"
      end
    end
  end
end
