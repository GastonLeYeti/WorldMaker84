require "rails_helper"

# Acceptance specs for Trello YmJ1nwXD (screen of the creation of a party,
# step 1 « Univers »), criterion 5: planche "Création 1 — Univers", design
# system only, texts from fr.yml, real interactive elements with an accessible
# name, stepper announcing the current step.
# Not automatable here (manual audit of the reviewer / the client): 44 px
# targets, 4.5:1 contrast, visible focus ring and focus order.
# Contract: spec/support/party_creation_screen_helpers.rb.
RSpec.describe "Party creation screen: audit", type: :request do
  include_context "création de partie, étape Univers"

  before { sign_in_as(gm_a) }

  let(:queries) { [ {}, { universe_id: far_west.id }, { universe_id: "blank" } ] }

  def each_state
    queries.each do |query|
      open_creation(**query)
      expect(response).to have_http_status(:ok)
      yield page_doc, query
    end
  end

  def zones(doc) = [ doc.at_css("main"), creation_stepper(doc), doc.at_css("footer") ].compact.uniq

  describe "criterion 5: planche Création 1, labels of config/locales/fr.yml" do
    it "shows the labels of the planche, each one present in fr.yml" do
      expected = [ "Nouvelle partie", "Dans quel univers ?", "Vos univers", "Univers officiels", "Univers vierge",
                   "Composer un univers", "Annuler", "Continuer", *PartyCreationScreenHelpers::STEP_NAMES ]
      open_creation

      expected.each do |label|
        expect(page_text).to include(label)
        expect(locale_values.any? { |value| value.include?(label) }).to be(true), "« #{label} » is not in fr.yml"
      end
      expect(page_text).to match(/Partir d[’']autre chose/)
    end

    it "announces « Étape 1 sur 3 »" do
      open_creation

      expect(page_text).to match(/Étape\s*1\s*sur\s*3/)
    end

    it "takes every text of the screen and the stepper from fr.yml (data and numbers aside)" do
      each_state do |doc, query|
        expect(doc.at_css("main")).not_to be_nil
        unknown = zones(doc).flat_map { |zone| unlocalized_texts(zone, data_values) }.uniq.reject { |piece| data_monograms.include?(piece) }
        expect(unknown).to be_empty, "texts absent from fr.yml for #{query.inspect}: #{unknown.inspect}"
      end
    end

    it "uses design system classes only: no inline style nor literal colour" do
      each_state do |doc, _query|
        zones(doc).each do |zone|
          expect(zone.to_html).not_to match(/\sstyle=/)
          expect(zone.to_html).not_to match(/#[0-9a-fA-F]{3,8}\b|(?:rgb|hsl)a?\(/)
        end
      end
    end

    it "sends « Annuler » back to the dashboard" do
      open_creation
      cancel = control_named(page_doc, "Annuler")

      expect(cancel&.name).to eq("a")
      expect(URI(cancel["href"]).path).to eq(DashboardController::PATH)
    end

    it "shows « Composer un univers » disabled, with a visible written reason, never as a live link" do
      open_creation
      doc = page_doc
      compose = doc.css("a, button, [role='button'], [role='link']").find { |node| accessible_name(doc, node).include?("Composer un univers") }

      expect(compose).not_to be_nil
      expect(compose["href"]).to be_blank
      expect(disabled_control?(compose)).to be(true)
      expect(described_by_text(doc, compose)).to be_present
    end
  end

  describe "criterion 5: real interactive elements with an accessible name" do
    it "makes every universe choice a real button or radio with the universe name in its accessible name" do
      doc = page_doc_after_open
      [ valmorne, ombrelieu, far_west, cyberpunk ].each do |universe|
        control = universe_choice(doc, universe)
        name = control.name == "button" ? accessible_name(doc, control) : choice_body(doc, control)&.text.to_s.squish

        expect(name).to include(universe.name)
      end
      expect(universe_choice(doc, "blank")).to be_present
    end

    it "gives every interactive element of the screen a non-empty accessible name, and no click handler on a non-interactive element" do
      each_state do |doc, query|
        zones(doc).each do |zone|
          interactive_nodes(zone).each do |node|
            expect(accessible_name(doc, node)).to be_present, "#{node.name} without accessible name for #{query.inspect}"
          end
          expect(zone.css("div[onclick], span[onclick], li[onclick]")).to be_empty
        end
      end
    end

    it "marks exactly the chosen universe as selected" do
      open_creation(universe_id: cyberpunk.id)
      doc = page_doc

      expect(selected?(universe_choice(doc, cyberpunk))).to be(true)
      [ valmorne, ombrelieu, far_west ].each { |other| expect(selected?(universe_choice(doc, other))).to be(false) }
      expect(selected?(universe_choice(doc, "blank"))).to be(false)
    end
  end

  describe "criterion 5: stepper announcing the current step to assistive technologies" do
    it "is a named navigation listing Univers, Joueurs, Calibrage in order" do
      each_state do |doc, _query|
        nav = creation_stepper(doc)
        expect(nav).not_to be_nil
        expect(accessible_name(doc, nav)).to be_present
        positions = PartyCreationScreenHelpers::STEP_NAMES.map { |name| nav.text.index(name) }
        expect(positions).to eq(positions.sort)
      end
    end

    it "marks exactly « Univers » with aria-current=\"step\" at step 1" do
      each_state do |doc, _query|
        current = creation_stepper(doc).css("[aria-current='step']")

        expect(current.size).to eq(1)
        expect(current.first.text.squish).to include("Univers")
      end
    end

    it "marks « Joueurs » with aria-current=\"step\" at step 2" do
      open_creation(step: 2, universe_id: far_west.id)
      current = creation_stepper(page_doc)&.css("[aria-current='step']").to_a

      expect(current.size).to eq(1)
      expect(current.first.text.squish).to include("Joueurs")
    end
  end

  def page_doc_after_open
    open_creation
    expect(response).to have_http_status(:ok)
    page_doc
  end
end
