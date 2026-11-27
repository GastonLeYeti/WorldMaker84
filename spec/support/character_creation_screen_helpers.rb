# Helpers for the screen of the creation of a player sheet, steps 1 (race) and
# 2 (job), with the "Aperçu de la fiche" panel (Trello TUSAgpFb).
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - route `GET /parties/:party_id/characters/new` (HTML), served to the
#   players of the table only; the game master, a stranger, a player of
#   another table and an account whose invitation is pending or declined get
#   the same 404 page as an unknown party; a visitor is sent to the sign-in
#   page;
# - query parameters, all optional: `step` (1 = Race, 2 = Métier; 1 when
#   absent), `race_id`, `job_id` (records of the universe of the party only:
#   any other id is never shown). The screen is a GET form: choosing a race
#   or a job re-requests the page (Turbo Frame / Stimulus requestSubmit are
#   free), the server renders the preview;
# - a race choice is a `<button name="race_id" value="<id>">` (state in
#   aria-pressed) or an `<input type="radio" name="race_id" value="<id>">`
#   tied to a `<label>` (state in checked); same for the jobs with `job_id`.
#   Its button or label holds the name, the non-zero modifiers written
#   "<Characteristic> +N" / "<Characteristic> −N" (typographic minus) and
#   "Compétence raciale" / "Compétence de métier" with the own skill, plus the
#   origin badge (source universe name, as text or as accessible name) when
#   the record comes from a source universe;
# - the stepper is a `<nav>` named "Étapes de création", with the four step
#   names in order, the current one carrying aria-current="step";
# - the preview is an `<aside>` named "Aperçu de la fiche" (aria-label or
#   aria-labelledby); once a race and a job are chosen it shows their names
#   and, per characteristic, an element `[data-characteristic="<key>"]`
#   (strength, dexterity, constitution, intelligence, wisdom, charisma) whose
#   text holds the French name, the total and the decomposition "Base 10",
#   "Race +3", "Métier 0", "Points 0" in that order. Every value comes from
#   Rules::CharacterSheet.call on the server, never from the browser;
# - the only fields the screen can send are race_id, job_id, step (plus, for
#   the later steps, points[<key>], bonus_skill_id and authenticity_token);
# - the dashboard of a player of the table who has no sheet yet links to the
#   screen ("invitation acceptée, fiche à créer");
# - every text comes from config/locales/fr.yml; no PV nor défense is shown.
module CharacterCreationScreenHelpers
  CHARACTERISTIC_NAMES = { strength: "Force", dexterity: "Dextérité", constitution: "Constitution",
                           intelligence: "Intelligence", wisdom: "Sagesse", charisma: "Charisme" }.freeze
  STEP_NAMES = [ "Race", "Métier", "Caractéristiques", "Compétence bonus" ].freeze
  PREVIEW_NAME = "Aperçu de la fiche".freeze
  STEPPER_NAME = "Étapes de création".freeze
  ALLOWED_FIELDS = /\A(race_id|job_id|step|bonus_skill_id|name|authenticity_token|points\[(#{CHARACTERISTIC_NAMES.keys.join('|')})\])\z/
  MINUS = "−".freeze

  def screen_path(party, **query)
    path = "/parties/#{party.id}/characters/new"
    query.empty? ? path : "#{path}?#{query.to_query}"
  end

  def open_screen(party, **query) = get(screen_path(party, **query))

  def sign_in_as(user) = sign_in_via_form(email: user.email)

  def page_doc = Nokogiri::HTML5(response.body)

  def page_text = page_doc.text.squish

  # The choice control of +record+ (a Race or a Job) in +doc+; fails when absent.
  def choice_for(doc, record)
    field = record.is_a?(Race) ? "race_id" : "job_id"
    control = doc.at_css("button[name='#{field}'][value='#{record.id}'], input[type='radio'][name='#{field}'][value='#{record.id}']")
    return control if control

    raise RSpec::Expectations::ExpectationNotMetError, "no #{field} choice for #{record.name} (id #{record.id}) on the screen"
  end

  # Ids offered as choices for +field+ ("race_id" or "job_id").
  def offered_ids(doc, field)
    doc.css("button[name='#{field}'], input[type='radio'][name='#{field}']").map { |node| node["value"].to_i }.uniq.sort
  end

  # The element holding what the choice shows: the button, or the label of the radio.
  def choice_body(doc, control)
    return control if control.name == "button"

    (control["id"] && doc.at_css("label[for='#{control['id']}']")) || control.ancestors("label").first
  end

  def selected?(control)
    control.name == "button" ? control["aria-pressed"] == "true" : control.key?("checked")
  end

  def accessible_name(doc, node)
    labelled = node["aria-labelledby"].to_s.split.filter_map { |id| doc.at_css("##{id}")&.text&.squish }.join(" ")
    return labelled if labelled.present?
    return node["aria-label"].squish if node["aria-label"].present?
    return node["value"].to_s.squish if node.name == "input" && %w[submit button].include?(node["type"])

    if %w[input select textarea].include?(node.name)
      label = (node["id"] && doc.at_css("label[for='#{node['id']}']")) || node.ancestors("label").first
      return label.text.squish if label
    end
    [ node.text.squish, node.css("svg title, img[alt]").map { |n| n["alt"] || n.text }.join(" ").squish, node["title"].to_s.squish ].find(&:present?).to_s
  end

  def preview_panel(doc)
    doc.css("aside").find { |node| accessible_name(doc, node) == PREVIEW_NAME }
  end

  def preview_characteristic(doc, key)
    preview_panel(doc)&.at_css("[data-characteristic='#{key}']")
  end

  def stepper(doc)
    doc.css("nav").find { |node| accessible_name(doc, node) == STEPPER_NAME }
  end

  # A number not glued to another digit nor to a sign (a total, not a term).
  def standalone_number(value) = /(?<![\d+#{MINUS}-])#{value}(?!\d)/

  def signed(value) = value.negative? ? "#{MINUS}#{value.abs}" : (value.zero? ? "0" : "+#{value}")

  def decomposition_pattern(race:, job:, points: 0, base: 10)
    /Base\s*#{base}.*Race\s*#{Regexp.escape(signed(race))}.*Métier\s*#{Regexp.escape(signed(job))}.*Points\s*#{Regexp.escape(signed(points))}/m
  end

  # Named controls the screen could send: every field outside the forms that
  # post elsewhere (common header: sign-out...).
  def screen_field_names(doc, party)
    own = %r{\A/parties/#{party.id}/(characters|character_preview)}
    doc.css("input[name], select[name], textarea[name], button[name]").reject do |node|
      form = node.ancestors("form").first
      form && form["action"].present? && !URI(form["action"]).path.match?(own)
    end.map { |node| node["name"] }.uniq
  end

  def interactive_nodes(doc)
    doc.css("a[href], button, input:not([type='hidden']), select, textarea, [tabindex], [role='button']")
  end

  # --- texts from fr.yml -----------------------------------------------------

  def locale_values(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    return node.values.flat_map { |value| locale_values(value) } if node.is_a?(Hash)
    return node.flat_map { |value| locale_values(value) } if node.is_a?(Array)

    [ node.to_s.strip ]
  end

  # Literal pieces of the fr.yml values, between their interpolations and
  # their numbers (a number written in a label, "sur 6", reads like data).
  def locale_segments
    @locale_segments ||= locale_values.flat_map { |value| [ value ] + value.split(/%\{\w+\}|[+#{MINUS}-]?\d+/) }
                                      .map { |piece| strip_separators(piece) }.reject(&:empty?).to_set
  end

  def strip_separators(text) = text.gsub(/\A[\s·:—–,.;()\/«»]+|[\s·:—–,.;()\/«»]+\z/, "")

  # Pieces of the visible texts and accessible names of +node+ that come
  # neither from fr.yml nor from the data (+data_values+) nor from numbers.
  def unlocalized_texts(node, data_values)
    texts = node.xpath(".//text()[not(ancestor::script) and not(ancestor::style)]").map(&:text)
    texts += node.xpath(".//@aria-label | .//@title | .//@placeholder").map(&:value)
    texts += [ node["aria-label"] ].compact
    texts.map(&:squish).reject(&:empty?).flat_map { |text| unknown_pieces(text, data_values) }.uniq
  end

  def unknown_pieces(text, data_values)
    reduced = data_values.compact.map(&:to_s).reject(&:empty?).sort_by { |value| -value.length }
                         .reduce(text) { |acc, value| acc.gsub(value, "\u0000") }
    reduced = reduced.gsub(/[+#{MINUS}-]?\d+/, "\u0000")
    reduced.split("\u0000").map { |piece| strip_separators(piece.squish) }.reject(&:empty?)
           .reject { |piece| locale_segments.include?(piece) || locale_patterns.any? { |pattern| pattern.match?(piece) } }
  end

  # The fr.yml values holding an interpolation, as patterns (an interpolated
  # value such as a characteristic name fills the gap). Values made of
  # interpolations only are left out: they would match any text.
  def locale_patterns
    @locale_patterns ||= locale_values.map { |value| strip_separators(value) }
                                      .select { |value| value.match?(/%\{\w+\}/) && value.gsub(/%\{\w+\}/, "").strip.length >= 3 }
                                      .map { |value| /\A#{value.split(/%\{\w+\}/, -1).map { |part| Regexp.escape(part) }.join('.+?')}\z/ }
  end
end

RSpec.configure { |config| config.include CharacterCreationScreenHelpers, type: :character_creation_screen }

# A ready table "Les Tours de Brume" of universe "Ombrelieu", its game master,
# one player without sheet, and the race / job of criterion 3.
RSpec.shared_context "table de création de fiche" do
  include AccountsHelpers
  include PartyMembershipHelpers
  include CharacterCreationScreenHelpers

  let(:universe) { create(:universe, name: "Ombrelieu") }
  let(:party) { create(:party, :ready, name: "Les Tours de Brume", universe: universe) }
  let(:other_party) { create(:party, :ready, name: "Table voisine") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:race) { create(:race, universe: universe, name: "Ombrin", dexterity_modifier: 3, own_skill: "Vision des ombres") }
  let!(:job) { create(:job, universe: universe, name: "Éclaireur", charisma_modifier: -1, own_skill: "Pistage") }
  let!(:foreign_race) { create(:race, universe: other_party.universe, name: "Race étrangère", own_skill: "Secret étranger") }
  let!(:foreign_job) { create(:job, universe: other_party.universe, name: "Métier étranger", own_skill: "Savoir étranger") }

  def data_values
    [ CharacterCreationStepFourHelpers::DEFAULT_NAME, party.name, universe.name, game_master.pseudo, game_master.try(:readable_id), player.pseudo, player.try(:readable_id),
      *Race.where(universe_id: universe.id).flat_map { |r| [ r.name, r.own_skill, r.source_universe&.name ] },
      *Job.where(universe_id: universe.id).flat_map { |j| [ j.name, j.own_skill, j.source_universe&.name ] } ]
  end
end
