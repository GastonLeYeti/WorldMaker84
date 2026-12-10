# Helpers for the screen of the creation of a party, step 1 « Univers » and the
# three-step stepper (planche "Création 1 — Univers").
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - route `GET /parties/new` (HTML), served to any signed-in account; a visitor
#   is sent to the sign-in page;
# - query parameters, all optional: `step` (1 = Univers, 2 = Joueurs,
#   3 = Calibrage; 1 when absent) and `universe_id`, either the id of a universe
#   offered to the account (one of its own universes, or an official universe)
#   or the literal `blank` for the blank universe. Any other id (a universe of
#   another account, an unknown id) is never shown and counts as no choice.
#   The screen is a GET form: choosing a universe re-requests the page
#   (Turbo Frame / Stimulus requestSubmit are free), the choice travels in the
#   query from step to step. Nothing is written in the database before the
#   validation of the last step (no universe, no copy, no party);
# - a universe choice is a `<button name="universe_id" value="<id|blank>">`
#   (state in aria-pressed) or an `<input type="radio" name="universe_id"
#   value="<id|blank>">` tied to a `<label>` (state in checked). Its button or
#   label holds the universe name; for a universe of the account, its counts
#   written "<n> race(s)", "<n> métier(s)", "<n> arme(s)" (armories of the
#   universe); for an official universe, its number of races "<n> races"
#   (in the choice or in the heading of the officials section);
# - when an official universe is chosen, the page shows a sentence holding
#   "référentiel sera copié dans un univers propre à cette table";
# - « Continuer » is a link or a submit button of a GET form leading to
#   `step=2` with the `universe_id` chosen; without a choice it is disabled
#   (`disabled`, or `aria-disabled="true"` with no href) and its
#   `aria-describedby` points to a visible text explaining why. A forged
#   request for step 2 or 3 without a valid choice renders (or redirects to)
#   step 1 with that same text;
# - step 2 holds a « Retour » link (or a stepper link to step 1) carrying the
#   choice back to step 1;
# - « Composer un univers » is shown disabled (no href, `disabled` or
#   `aria-disabled="true"`) with a visible reason referenced by its
#   `aria-describedby`;
# - the stepper is a `<nav>` with an accessible name, listing « Univers »,
#   « Joueurs », « Calibrage » in order, the current one carrying
#   aria-current="step";
# - every text comes from config/locales/fr.yml.
module PartyCreationScreenHelpers
  include AccountsHelpers
  include CharacterCreationScreenHelpers

  STEP_NAMES = %w[Univers Joueurs Calibrage].freeze
  COPY_SENTENCE = /référentiel sera copié dans un univers propre à cette table/
  CREATION_PATH = "/parties/new".freeze

  def creation_path(**query)
    query.empty? ? CREATION_PATH : "#{CREATION_PATH}?#{query.to_query}"
  end

  # Opens the creation screen and follows any redirection.
  def open_creation(**query)
    get(creation_path(**query))
    follow_redirect! while response.redirect? && URI(response.location).path == CREATION_PATH
  end

  # The choice control of +value+ (a Universe or "blank"); fails when absent.
  def universe_choice(doc, value)
    id = value.is_a?(Universe) ? value.id.to_s : value.to_s
    control = doc.at_css("button[name='universe_id'][value='#{id}'], input[type='radio'][name='universe_id'][value='#{id}']")
    return control if control

    raise RSpec::Expectations::ExpectationNotMetError, "no universe_id choice for #{value.try(:name) || value} on the screen"
  end

  # Values offered as universe choices.
  def offered_universe_values(doc)
    doc.css("button[name='universe_id'], input[type='radio'][name='universe_id']").map { |node| node["value"] }.uniq.sort
  end

  # The nav of the party creation: the one listing the three step names.
  def creation_stepper(doc)
    doc.css("nav").find { |nav| STEP_NAMES.all? { |name| nav.text.include?(name) } }
  end

  # Text of the step announced as current by the stepper.
  def current_step_name(doc)
    creation_stepper(doc)&.css("[aria-current='step']")&.map { |node| node.text.squish }&.join(" ")
  end

  # Interactive control whose accessible name is +name+.
  def control_named(doc, name)
    doc.css("a, button, input[type='submit'], input[type='button'], [role='button'], [role='link']")
       .find { |node| accessible_name(doc, node) == name }
  end

  def disabled_control?(node)
    return false if node.nil?
    return true if node.key?("disabled") || node["aria-disabled"] == "true" && node["href"].blank?

    false
  end

  # Visible text referenced by the aria-describedby of +node+ ("" when none).
  def described_by_text(doc, node)
    node["aria-describedby"].to_s.split.filter_map do |id|
      target = doc.at_css("##{id}")
      target.text.squish if target && visible_node?(target)
    end.join(" ").squish
  end

  # Not hidden from sight: no hidden attribute nor visually-hidden class up the tree.
  def visible_node?(node)
    [ node, *node.ancestors.select { |a| a.is_a?(Nokogiri::XML::Element) } ].none? do |element|
      element.key?("hidden") || element["class"].to_s.match?(/sr-only|visually-hidden/)
    end
  end

  # Activates +control+ (link, or submit button of a GET form) like a browser
  # and follows the redirections.
  def activate(doc, control)
    if control.name == "a"
      get(control["href"])
    else
      form = control.ancestors("form").first || (control["form"] && doc.at_css("form##{control['form']}"))
      raise RSpec::Expectations::ExpectationNotMetError, "« #{control.text.squish} » is neither a link nor a form button" unless form

      method = (form["method"].presence || "get").downcase
      expect(method).to eq("get"), "the creation steps must not post anything before the last step"
      get(form["action"].presence || CREATION_PATH, params: form_params(form, control))
    end
    follow_redirect! while response.redirect?
  end

  # Fields a browser would send for +form+ when +control+ submits it.
  def form_params(form, control)
    fields = form.css("input[name], select[name], textarea[name]").reject { |n| n.key?("disabled") }.filter_map do |node|
      next if %w[submit button image reset].include?(node["type"])
      next if %w[radio checkbox].include?(node["type"]) && !node.key?("checked")

      value = node.name == "select" ? node.at_css("option[selected]")&.[]("value") : node["value"]
      [ node["name"], value.to_s ]
    end
    fields << [ control["name"], control["value"].to_s ] if control["name"].present?
    fields.to_h
  end

  # Values of fr.yml with their spaces normalised like the page text (a
  # non-breaking space before « ? » reads as a plain space once squished).
  def locale_values(...) = super.map(&:squish)

  # Counts of every table the creation must leave untouched before validation.
  def referential_snapshot
    [ Universe, Race, Job, Armory, Creature, Party, PartyMembership ].map(&:count)
  end

  # Monograms a universe tile may derive from a name ("FM" for "Fantasy médiévale").
  def monograms(name)
    words = name.to_s.split(/[\s\/-]+/).reject(&:empty?)
    [ name.to_s[0], name.to_s[0, 2], words.map { |w| w[0] }.join, words.first(2).map { |w| w[0] }.join ].compact.flat_map { |m| [ m, m.upcase ] }
  end
end

# Two game masters A and B, each with own universes, and two official universes
# of six races each.
RSpec.shared_context "création de partie, étape Univers" do
  include PartyCreationScreenHelpers

  let!(:gm_a) { create(:user, pseudo: "Gaston") }
  let!(:gm_b) { create(:user, pseudo: "Bertille") }

  let!(:valmorne) do
    create(:universe, owner: gm_a, name: "Valmorne").tap do |u|
      create_list(:race, 3, universe: u)
      create_list(:job, 2, universe: u)
      create_list(:armory, 4, universe: u)
    end
  end
  let!(:ombrelieu) do
    create(:universe, owner: gm_a, name: "Ombrelieu").tap do |u|
      create(:race, universe: u)
      create(:job, universe: u)
      create(:armory, universe: u)
    end
  end
  let!(:secret_of_b) do
    create(:universe, owner: gm_b, name: "Abysses de Bertille").tap do |u|
      create(:race, universe: u, name: "Race secrète de Bertille")
      create(:job, universe: u, name: "Métier secret de Bertille")
      create(:armory, universe: u, name: "Arme secrète de Bertille")
    end
  end
  let!(:far_west) do
    create(:universe, :official, name: "Far-West").tap { |u| create_list(:race, 6, universe: u) }
  end
  let!(:cyberpunk) do
    create(:universe, :official, name: "Cyberpunk").tap { |u| create_list(:race, 6, universe: u) }
  end

  def data_values
    names = Universe.where(id: [ valmorne.id, ombrelieu.id, far_west.id, cyberpunk.id ]).pluck(:name)
    [ gm_a.pseudo, gm_a.try(:readable_id), *names ]
  end

  # Monograms of the offered universes (the letter sigil of a tile is data too).
  def data_monograms
    Universe.where(id: [ valmorne.id, ombrelieu.id, far_west.id, cyberpunk.id ]).pluck(:name).flat_map { |name| monograms(name) }.to_set
  end
end
