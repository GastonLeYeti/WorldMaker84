require "rails_helper"

# Acceptance (ticket "Écran : tableau de bord (listes « Vous menez » et « Vous
# jouez », boutons Créer / Rejoindre une partie)"). Mock-up: Main.dc.html
# (« Vos parties »). Landmarks asked of the developer: header of
# spec/support/dashboard_helpers.rb.
RSpec.describe "Dashboard screen", type: :request do
  include AccountsHelpers
  include DashboardHelpers

  let!(:account) { dashboard_account("Gaston") }
  let!(:other_gm) { dashboard_account("Rhoswen") }

  describe "criterion 1: given an anonymous visitor, when they open the dashboard, then they are " \
           "redirected to the sign-in page and no party data is served" do
    let!(:party) { led_by(account, name: "Les Cendres de Valmorne") }

    it "redirects to the sign-in page" do
      open_dashboard

      expect(response).to redirect_to("/users/sign_in")
    end

    it "serves neither the name nor the link of any party" do
      open_dashboard

      expect(response.body).not_to include("Valmorne")
      expect(response.body).not_to include("/parties/#{party.id}")
    end

    it "answers 401 to a JSON request, without party data" do
      get dashboard_path, headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
      expect(response.body).not_to include("Valmorne")
    end
  end

  describe "criterion 2: given an account A and a party Y A is not a member of, when A opens the " \
           "dashboard, then Y appears in neither list nor anywhere in the page (neither its name " \
           "nor its identifier)" do
    let!(:mine) { led_by(account, name: "Les Cendres de Valmorne") }
    # Distinctive identifiers, far beyond the sequence, so that no number of the
    # page (SVG sizes, counts) can be mistaken for them.
    let!(:foreign) { led_by(other_gm, name: "Le Pacte du Sel", id: 98_765_431) }
    let!(:foreign_player_party) { played_by(dashboard_account("Kaelen"), name: "Les Tours de Brume", gm: other_gm, id: 98_765_432) }

    before { sign_in_dashboard(account) }

    def expect_no_trace_of(party)
      expect(response.body).not_to include(party.name)
      expect(response.body).not_to include("/parties/#{party.id}/")
      expect(party_ids_in(page_doc)).not_to include(party.id)
      expect(response.body).not_to include(party.id.to_s)
    end

    it "shows neither the name nor the identifier of a party led by someone else" do
      open_dashboard

      expect_no_trace_of(foreign)
      expect_no_trace_of(foreign_player_party)
    end

    it "keeps them out of both lists" do
      open_dashboard

      expect(party_ids_in(list_section(:led))).to eq([ mine.id ])
      expect(party_ids_in(list_section(:played))).to be_empty
    end

    [ { party_id: :foreign }, { user_id: :other_gm }, { id: :foreign }, { as: :other_gm } ].each do |forged|
      it "ignores the forged parameter #{forged.keys.first}" do
        params = forged.transform_values { |name| send(name).id }
        open_dashboard(params)

        expect(response).to have_http_status(:ok)
        expect_no_trace_of(foreign)
        expect(party_ids_in(list_section(:led))).to eq([ mine.id ])
      end
    end

    it "exposes the e-mail address of no account" do
      open_dashboard

      [ account, other_gm ].each { |user| expect(response.body).not_to include(user.email) }
    end

    it "builds the lists through the PartyPolicy scope, never with Party.find or Party.all" do
      sources = Rails.root.glob("app/{controllers,components,views,queries,models}/**/*dashboard*{,/**/*}")
                    .select(&:file?).map(&:read).join("\n")

      expect(sources).to match(/policy_scope/)
      expect(sources).not_to match(/Party\.(find|all|where|find_by)\b/)
    end
  end

  describe "criterion 3: given an account game master of party X and player of party Z, when it " \
           "opens the dashboard, then X is only in « Vous menez » and Z only in « Vous jouez »" do
    let!(:led) { led_by(account, name: "Les Cendres de Valmorne") }
    let!(:played) { played_by(account, name: "La Marche des Neuf Portes", gm: other_gm) }

    before do
      sign_in_dashboard(account)
      open_dashboard
    end

    it "answers 200 with the two lists" do
      expect(response).to have_http_status(:ok)
      expect(list_section(:led)).not_to be_nil
      expect(list_section(:played)).not_to be_nil
    end

    it "lists X only in « Vous menez »" do
      expect(party_ids_in(list_section(:led))).to eq([ led.id ])
      expect(list_section(:led).text).to include("Les Cendres de Valmorne")
    end

    it "lists Z only in « Vous jouez »" do
      expect(party_ids_in(list_section(:played))).to eq([ played.id ])
      expect(list_section(:played).text).to include("La Marche des Neuf Portes")
    end

    it "does not show X's name in « Vous jouez » nor Z's in « Vous menez »" do
      expect(list_section(:played).text).not_to include("Les Cendres de Valmorne")
      expect(list_section(:led).text).not_to include("La Marche des Neuf Portes")
    end

    it "opens the « Partie » tab of each party from its card" do
      hrefs = (party_links(list_section(:led)) + party_links(list_section(:played))).map { |link| URI(link["href"]).path }

      expect(hrefs).to contain_exactly(match(%r{\A/parties/#{led.id}/partie(-mj)?\z}), "/parties/#{played.id}/partie")
      hrefs.each do |href|
        get href
        follow_redirect! while response.redirect?
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "criterion 4: given parties « en génération », « prête » and « échec », when the " \
           "dashboard is displayed, then each card states its status in words (never by colour " \
           "alone) and all cards have the same height" do
    let!(:generating) { led_by(account, name: "Sous les Racines d'Ombrelieu", state: :generating) }
    let!(:ready) { led_by(account, name: "Les Cendres de Valmorne", state: :ready) }
    let!(:failed) { led_by(account, name: "Le Pacte du Sel", state: :failed) }
    let!(:played) { played_by(account, name: "La Marche des Neuf Portes", gm: other_gm, state: :ready) }

    before do
      sign_in_dashboard(account)
      open_dashboard
    end

    def card_for(party)
      (cards_of(:led) + cards_of(:played)).find { |link, _card| URI(link["href"]).path.match?(%r{\A/parties/#{party.id}/}) }
    end

    { generating: "En génération", ready: "Prête", failed: "Échec" }.each do |name, label|
      it "writes « #{label} » on the card of the #{name} party" do
        _link, card = card_for(send(name))

        expect(card).not_to be_nil
        expect(card.text.squish).to include(label)
      end
    end

    it "takes the status words from config/locales/fr.yml" do
      expect(fr_values).to include("En génération", "Prête", "Échec")
    end

    it "states the status on the cards of « Vous jouez » too" do
      _link, card = card_for(played)

      expect(card.text.squish).to include("Prête")
    end

    it "never writes the status of another card on a card" do
      _link, card = card_for(failed)

      expect(card.text).not_to include("Prête")
      expect(card.text).not_to include("En génération")
    end

    it "gives every card a fixed height declared in the stylesheets" do
      (cards_of(:led) + cards_of(:played)).each do |link, card|
        expect(card_heights(link, card)).not_to be_empty, "card #{link['href']} has no fixed height"
      end
    end

    it "gives all cards, whatever their status, the same height" do
      heights = (cards_of(:led) + cards_of(:played)).map { |link, card| card_heights(link, card).uniq.sort }

      expect(heights.size).to eq(4)
      expect(heights.uniq.size).to eq(1)
      expect(heights.first.size).to eq(1)
    end
  end

  describe "criterion 5: given an account without any party, when it opens the dashboard, then " \
           "each list shows an empty state written in words, and « Créer une partie » and " \
           "« Rejoindre une partie » have the same dimensions" do
    before do
      led_by(other_gm, name: "Le Pacte du Sel")
      sign_in_dashboard(account)
      open_dashboard
    end

    def empty_state_texts(key)
      section = list_section(key)
      headings = section.css("h2, h3, h4").map { |heading| heading.text.squish }
      section.xpath(".//text()").map { |node| node.text.squish }
             .reject { |text| text.empty? || text.match?(/\A\d+\z/) || headings.any? { |heading| heading.include?(text) } }
    end

    DashboardHelpers::LISTS.each do |key, label|
      it "shows no card in « #{label} »" do
        expect(party_links(list_section(key))).to be_empty
      end

      it "writes an empty state in words, from config/locales/fr.yml, in « #{label} »" do
        texts = empty_state_texts(key)

        expect(texts).not_to be_empty
        expect(texts & fr_values).not_to be_empty
      end
    end

    it "shows « Créer une partie » and « Rejoindre une partie »" do
      expect(control_named("Créer une partie")).not_to be_nil
      expect(control_named("Rejoindre une partie")).not_to be_nil
    end

    it "builds both with the design system button, of the same size and shape (only the fill differs)" do
      create_classes = control_named("Créer une partie")["class"].to_s.split
      join_classes = control_named("Rejoindre une partie")["class"].to_s.split

      expect(create_classes).to include("ds-button")
      expect(join_classes).to include("ds-button")
      variants = DashboardHelpers::VARIANT_CLASSES
      expect((create_classes - variants).sort).to eq((join_classes - variants).sort)
    end

    it "never shows a dead link: each one is a link that answers, or an inert disabled button" do
      [ "Créer une partie", "Rejoindre une partie" ].each do |label|
        control = control_named(label)
        if control.name == "a"
          href = control["href"]
          get href
          follow_redirect! while response.redirect?
          expect(response).to have_http_status(:ok), "« #{label} » links to #{href}, which does not answer"
          open_dashboard
        else
          inert = !control["disabled"].nil? || control["aria-disabled"] == "true"
          expect(inert).to be(true), "« #{label} » is an active button that leads nowhere"
        end
      end
    end
  end

  describe "criterion 6: given the rendered page, when audited, then it matches the dashboard " \
           "mock-up, uses only design system components without inline style, takes its labels " \
           "from config/locales/fr.yml, offers targets of at least 44 px and gives an accessible " \
           "name to every interactive element" do
    before do
      led_by(account, name: "Les Cendres de Valmorne")
      played_by(account, name: "La Marche des Neuf Portes", gm: other_gm)
      sign_in_dashboard(account)
      open_dashboard
    end

    [ "Tableau de bord", "Vos parties", "Vous menez", "Vous jouez", "Créer une partie", "Rejoindre une partie" ].each do |label|
      it "shows the label « #{label} » of the mock-up, defined in config/locales/fr.yml" do
        expect(main_node.text.squish).to include(label)
        expect(fr_values).to include(label)
      end
    end

    it "has a single h1" do
      expect(main_node.css("h1").size).to eq(1)
    end

    it "has no style attribute in the page" do
      expect(page_doc.css("main [style], main[style]")).to be_empty
    end

    it "has no literal colour nor style attribute in the views" do
      views = Rails.root.glob("app/{views,components}/**/*.{erb,rb}").reject { |file| file.to_s.match?(/mailer/) }

      expect(views.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|\sstyle=|font-family/) }.map(&:to_s)).to be_empty
    end

    it "has no literal colour, font family or pixel radius in stylesheets outside the token file" do
      sheets = Rails.root.glob("app/assets/stylesheets/**/*.css").reject { |file| file.read.include?(":root") }
      offenders = sheets.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|font-family\s*+:\s*+(?!var\()|border-radius\s*:\s*[0-9.]+(px|rem|em)/) }

      expect(offenders.map(&:to_s)).to be_empty
    end

    it "takes the headings, buttons and links outside the party cards from config/locales/fr.yml" do
      cards = party_links(main_node)
      texts = main_node.css("h1, h2, h3, h4, button, a").reject { |node| cards.include?(node) || node.ancestors.any? { |a| cards.include?(a) } }
                       .map { |node| accessible_name(node).gsub(/\d+/, "").squish }.reject(&:empty?)

      expect(texts).not_to be_empty
      expect(texts - fr_values).to be_empty
    end

    it "gives an accessible name to every link and button" do
      nameless = main_node.css("a, button").select { |node| accessible_name(node).empty? }

      expect(nameless.map(&:to_html)).to be_empty
    end

    it "makes every link and button a design system button or a card of fixed height of at least 44 px" do
      cards = party_links(main_node)
      main_node.css("a, button").each do |node|
        if cards.include?(node)
          section = node.ancestors("section").first
          expect(card_heights(node, card_node(node, section))).to all(be >= 44)
        else
          expect(node["class"].to_s.split & %w[ds-button ds-icon-button]).not_to be_empty, "#{node.to_html} is not a 44 px control"
        end
      end
    end
  end
end
