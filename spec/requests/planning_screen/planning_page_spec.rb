require "rails_helper"
require "json"

# Acceptance (Trello h6HgRN4X "Écran Planning : calendrier mensuel et séances à
# venir de toutes les tables du compte, réponse d'un joueur depuis
# l'application"), server side: the HTML page that mounts the Planning island.
# The island itself is covered by app/frontend/components/PlanningIsland.test.jsx
# (Vitest): calendar, list, answers, time zones, empty state.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - `GET /planning` is an HTML page for a signed-in account, outside any party
#   (common header, no party shell). An anonymous visitor is redirected to the
#   sign-in page;
# - it holds one element `[data-island="planning"]` whose `data-island-props`
#   is a JSON object with `labels`: a flat object of texts of
#   config/locales/fr.yml, at least the keys of PLANNING_LABEL_KEYS below (the `count_*`
#   values carry the `%{count}` placeholder). The island reads the sessions
#   from `GET /planning/sessions` only (the server read of the Planning); if
#   the page embeds sessions in its props, they come from the same projection;
# - the texts of the mockup (PLANNING_MOCKUP_TEXTS) are rendered by the page or are
#   labels of the island, word for word;
# - the "Vous êtes prévenu par e-mail" block links to the Profile page: an
#   `a[href="/profil"]` in the HTML, or a `profilePath` prop equal to "/profil";
# - the page carries the CSRF meta tag (read by the island when it answers)
#   and the Vite entry point `application`;
# - no e-mail address of any member anywhere in the page.
#
# The island sources are app/frontend/components/Planning*.jsx (and optional
# app/frontend/lib/planning*.js); their stylesheet, if any, is
# app/assets/stylesheets/screens_planning.css.
#
# Not automatable here: axe-core audit (no browser in the suite), visual
# conformity of the calendar cell (radius 10, surface 2, copper ring, filled /
# tinted pill), contrast and 44 px targets: screenshots and audit in the PR.
RSpec.describe "Planning page (React island)", type: :request do
  include PlanningReadHelpers
  include AccountsHelpers

  PLANNING_PAGE_PATH = "/planning".freeze
  PLANNING_PROFILE_PATH = "/profil".freeze

  PLANNING_LABEL_KEYS = %w[
    previous_month next_month role_gm role_player
    answer_present answer_maybe answer_absent answer_saved
    status_present status_maybe status_absent status_no_response
    count_present count_maybe count_absent count_no_response
    empty
  ].freeze

  # Labels of the mockup design/Planning.dc.html, taken word for word.
  PLANNING_MOCKUP_LABELS = {
    "role_gm" => "Vous menez", "role_player" => "Vous jouez",
    "answer_present" => "Je serai là", "answer_maybe" => "Peut-être", "answer_absent" => "Absent"
  }.freeze

  PLANNING_MOCKUP_TEXTS = [ "Toutes vos parties", "Planning", "Séances à venir", "Vous êtes prévenu par e-mail",
                   "Régler les notifications" ].freeze

  # Words of the screen that must never be written in the island sources.
  PLANNING_HARDCODED_WORDS = [ "Vous menez", "Vous jouez", "Je serai là", "Peut-être", "Absent", "Présent",
                      "Sans réponse", "sans réponse", "Séances à venir", "Mois suivant", "Mois précédent",
                      "octobre", "novembre", "Toutes vos parties" ].freeze
  PLANNING_COLOR_LITERAL = /#[0-9a-fA-F]{3,8}\b|rgba?\(|hsla?\(/

  let(:now) { Time.utc(2026, 11, 1, 10, 0) }

  before { travel_to now }
  after { travel_back }

  def visit_page_as(user)
    reset!
    sign_in_as(user)
    get PLANNING_PAGE_PATH
  end

  def document = Nokogiri::HTML(response.body)

  def island_props
    element = document.at_css('[data-island="planning"]')
    raise "no [data-island=\"planning\"] element in the page" if element.nil?

    JSON.parse(element["data-island-props"].to_s)
  end

  def deep_strings(value)
    case value
    when Hash then value.values.flat_map { |item| deep_strings(item) }
    when Array then value.flat_map { |item| deep_strings(item) }
    when String then [ value ]
    else []
    end
  end

  def french_texts
    I18n.backend.send(:init_translations) unless I18n.backend.initialized?
    deep_strings(I18n.backend.send(:translations).fetch(:fr)).to_set
  end

  # Visible texts of the page: server HTML text and island labels.
  def page_texts
    document.css("body").text.split(/\s*\n\s*/).map(&:strip) + deep_strings(island_props)
  end

  def island_sources
    files = Rails.root.glob("app/frontend/components/Planning*.jsx").reject { |file| file.to_s.end_with?(".test.jsx") } +
            Rails.root.glob("app/frontend/lib/planning*.js").reject { |file| file.to_s.end_with?(".test.js") }
    raise "no app/frontend/components/Planning*.jsx source (feature absent)" if files.empty?

    files
  end

  describe "criterion 1: only the tables of the account, no e-mail, sign-in required" do
    let(:account) { create(:user, email: "a.account@example.com") }
    let!(:led) { party_led_by(account, name: "Les Cendres de Valmorne") }
    let!(:played) { party_led_by(name: "La Marche des Neuf Portes").tap { |party| join_as_player(party, account) } }
    let!(:foreign) { party_led_by(name: "Table Interdite Q") }
    let!(:foreign_player) { join_as_player(foreign, create(:user, email: "q.player@example.com")).user }
    let!(:sessions) do
      [ session_on(led, starts_at: Time.utc(2026, 11, 14, 19)), session_on(played, starts_at: Time.utc(2026, 11, 21, 19)),
        session_on(foreign, starts_at: Time.utc(2026, 11, 15, 19)) ]
    end
    let(:all_members) { PartyMembership.includes(:user).map(&:user) }

    it "A's Planning page shows no session nor name of the foreign party Q" do
      visit_page_as(account)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Table Interdite Q")
      expect(response.body).not_to include(foreign_player.pseudo)
    end

    it "no e-mail address of any member appears in the rendered HTML of A's page" do
      visit_page_as(account)

      expect(response).to have_http_status(:ok)
      all_members.each { |member| expect(response.body).not_to include(member.email) }
      expect(response.body).not_to match(/[\w.+-]+@example\.com/)
    end

    it "the anonymous visitor trying to open the page is sent to the sign-in page, with no island" do
      get PLANNING_PAGE_PATH

      expect(response).to have_http_status(:redirect)
      expect(response.location).to include("/users/sign_in")
      expect(response.body).not_to include('data-island="planning"')
    end
  end

  describe "criterion 2: a player answers for himself from the Planning page" do
    let(:account) { create(:user) }
    let!(:party) { party_led_by(name: "La Marche des Neuf Portes") }
    let!(:membership) { join_as_player(party, account) }
    let!(:fellow_membership) { join_as_player(party) }
    let!(:upcoming) { session_on(party, starts_at: Time.utc(2026, 11, 14, 19)) }

    def csrf_token_of_the_page
      token = document.at_css('meta[name="csrf-token"]')&.[]("content")
      raise "no CSRF meta tag on the Planning page" if token.blank?

      token
    end

    # The request the island sends when A picks "peut-être", with the CSRF
    # token read from the Planning page, plus forged member identifiers.
    def answer_maybe_from_the_page
      reset!
      sign_in_as(account)
      with_forgery_protection do
        get PLANNING_PAGE_PATH
        token = csrf_token_of_the_page
        put "/parties/#{party.id}/game_sessions/#{upcoming.id}/attendance",
            params: { attendance: { status: status_key(:maybe), party_membership_id: fellow_membership.id,
                                    user_id: fellow_membership.user_id } }.to_json,
            headers: PlanningReadHelpers::JSON_HEADERS.merge("CONTENT_TYPE" => "application/json", "X-CSRF-Token" => token)
      end
    end

    it "with the CSRF token of the page, A's answer « peut-être » to S2 is recorded in database" do
      answer_maybe_from_the_page

      expect(response).to have_http_status(:ok)
      expect(GameSessionAttendance.find_by(game_session: upcoming, party_membership: membership)&.status)
        .to eq(status_key(:maybe))
    end

    it "the request never answers for another member, even with a forged member identifier" do
      answer_maybe_from_the_page

      expect(GameSessionAttendance.where(game_session: upcoming, party_membership: fellow_membership)).to be_empty
    end
  end

  describe "criterion 6: texts from config/locales/fr.yml, mockup labels, no inline style nor colour literal" do
    let(:account) { create(:user) }

    it "mounts the island with every label of the contract, all taken from config/locales/fr.yml" do
      visit_page_as(account)

      labels = island_props.fetch("labels")
      expect(labels.keys).to include(*PLANNING_LABEL_KEYS)
      expect(deep_strings(labels) - french_texts.to_a).to eq([])
      %w[count_present count_maybe count_absent count_no_response].each do |key|
        expect(labels[key]).to include("%{count}"), "labels.#{key} has no %{count} placeholder"
      end
    end

    it "takes the labels of the mockup word for word" do
      visit_page_as(account)

      expect(island_props.fetch("labels").slice(*PLANNING_MOCKUP_LABELS.keys)).to eq(PLANNING_MOCKUP_LABELS)
    end

    it "shows the texts of the mockup (eyebrow, title, list heading, e-mail block)" do
      visit_page_as(account)

      PLANNING_MOCKUP_TEXTS.each { |text| expect(page_texts).to include(text), "missing text: #{text}" }
    end

    it "links the e-mail block to the Profile page" do
      visit_page_as(account)

      html_link = document.css("a[href='#{PLANNING_PROFILE_PATH}']").any? { |link| link.text.include?("Régler les notifications") }
      expect(html_link || island_props["profilePath"] == PLANNING_PROFILE_PATH).to be(true)
    end

    it "carries the CSRF meta tag and the Vite entry point of the island" do
      reset!
      sign_in_as(account)
      with_forgery_protection { get PLANNING_PAGE_PATH }

      expect(document.at_css('meta[name="csrf-token"]')&.[]("content")).to be_present
      expect(document.css("script[src]").map { |script| script["src"] }).to include(a_string_matching(/application/))
    end

    it "registers the island as `planning` in app/frontend/islands.jsx" do
      expect(Rails.root.join("app/frontend/islands.jsx").read).to match(/\bplanning\s*:/)
    end

    it "writes no visible French text in the island sources" do
      island_sources.each do |file|
        source = file.read
        PLANNING_HARDCODED_WORDS.each { |word| expect(source).not_to include(word), "#{file.basename} writes « #{word} »" }
      end
    end

    it "adds no inline style nor colour literal in the island sources and the Planning stylesheet" do
      island_sources.each do |file|
        source = file.read
        expect(source).not_to match(/\sstyle=[{"]/), "#{file.basename} has an inline style"
        expect(source).not_to match(PLANNING_COLOR_LITERAL), "#{file.basename} has a colour literal"
      end
      stylesheet = Rails.root.join("app/assets/stylesheets/screens_planning.css")
      expect(stylesheet.read).not_to match(PLANNING_COLOR_LITERAL) if stylesheet.exist?
    end
  end

  describe "criterion 7: empty state" do
    let(:account) { create(:user) }

    it "opens without error for an account with no upcoming session, with the empty-state text from fr.yml" do
      visit_page_as(account)

      expect(response).to have_http_status(:ok)
      expect(french_texts).to include(island_props.fetch("labels").fetch("empty"))
    end
  end
end
