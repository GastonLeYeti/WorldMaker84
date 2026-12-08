# Helpers for step 4 « Compétence bonus » of the sheet creation screen, its
# final summary and « Créer ma fiche » (Trello DTjk102F), on top of
# CharacterCreationScreenHelpers and CharacterCreationStepThreeHelpers.
#
# Contract fixed by the acceptance specs:
# - same route and access as steps 1 to 3: `GET /parties/:party_id/characters/new`
#   with `step=4`, `race_id`, `job_id`, `points[<key>]` and, once chosen,
#   `bonus_skill_id`. Step 4 is reachable once a race, a job and the six
#   points are spread (total 6); at step 3 with nothing left, « Continuer »
#   leads to step 4; a forged step 4 with points left renders step 3;
# - every Skill of the global pool is a choice of step 4: a
#   `<button name="bonus_skill_id" value="<id>">` (state in aria-pressed) or an
#   `<input type="radio" name="bonus_skill_id" value="<id>">` tied to a
#   `<label>` (state in checked). A choice submits the GET form of the screen
#   (step, race_id, job_id and the points travel with it);
# - a pool skill whose name equals the racial or the job skill (ignoring case,
#   leading / trailing spaces and accents, as Rules::CharacterSheet.skill_key)
#   carries the `disabled` attribute and its reason « déjà acquise — raciale »
#   or « déjà acquise — métier » is in its accessible name, in the text of its
#   aria-describedby target, or in its own text (never aria-hidden). A forged
#   `bonus_skill_id` of such a skill selects nothing;
# - « Créer ma fiche » is a real submit control (`<button>` or
#   `<input type="submit">`) of a `<form method="post">` whose action is
#   `/parties/:party_id/characters` (Turbo drives it: no `data-turbo="false"`,
#   so the submitter is disabled while the request runs). The form carries
#   race_id, job_id, bonus_skill_id, the six `points[<key>]` and the
#   authenticity token. Without a choosable bonus skill no such form is
#   rendered (or its submitter is `disabled` with its reason written in the
#   footer) and nothing posts to the creation;
# - the HTML submission (form-encoded, Accept text/html) answers, on success,
#   a redirect to the « Ma fiche » tab of the party; on a refusal, status 422
#   with the screen re-rendered: the error message (config/locales/fr.yml) is
#   written in the main area, the race, the job, the points and the bonus skill
#   chosen are still shown, no sheet is announced as created. The JSON
#   contract of Hms0KlC7 stays unchanged;
# - the summary is the `<aside>` « Aperçu de la fiche » (the planche titles it
#   « Récapitulatif final » at step 4: both names are accepted) and lists the
#   three skills with their origin « Raciale », « Métier », « Bonus ».
# - the character name (Trello GRKN6QQO) travels as the `name` field: a
#   visible text field at the step chosen by the developer, carried by the
#   GET form of the screen and by the creation form (hidden or visible). The
#   query of the screen may carry it (`name=`); the specs below submit the
#   creation form as a player who typed DEFAULT_NAME in that field.
module CharacterCreationStepFourHelpers
  FULL_POINTS = { strength: 2, dexterity: 2, constitution: 2 }.freeze
  CREATE_LABEL = "Créer ma fiche".freeze
  RACIAL_REASON = "déjà acquise — raciale".freeze
  JOB_REASON = "déjà acquise — métier".freeze
  SUMMARY_NAMES = [ "Aperçu de la fiche", "Récapitulatif final" ].freeze
  ZERO_POINTS = %i[strength dexterity constitution intelligence wisdom charisma].index_with { 0 }.freeze
  HTML_HEADERS = { "ACCEPT" => "text/html, application/xhtml+xml" }.freeze
  DEFAULT_NAME = "Ysolde la Grise".freeze

  def step4_query(race:, job:, points: FULL_POINTS, bonus: nil, name: DEFAULT_NAME)
    query = { step: 4, race_id: race.id, job_id: job.id, points: points }
    query[:name] = name if name
    query[:bonus_skill_id] = bonus.id if bonus
    query
  end

  def creation_path(party) = "/parties/#{party.id}/characters"

  # The choice control of +skill+ at step 4; fails when absent.
  def bonus_choice(doc, skill)
    control = doc.at_css("main button[name='bonus_skill_id'][value='#{skill.id}'], " \
                         "main input[type='radio'][name='bonus_skill_id'][value='#{skill.id}']")
    return control if control

    raise RSpec::Expectations::ExpectationNotMetError, "no bonus skill choice for #{skill.name.inspect} (id #{skill.id}) on the screen"
  end

  def offered_bonus_ids(doc)
    doc.css("main button[name='bonus_skill_id'], main input[type='radio'][name='bonus_skill_id']").map { |node| node["value"].to_i }.uniq.sort
  end

  # Everything a screen reader can read for +control+: accessible name,
  # description and its own readable text (or the one of its label).
  def spoken_text(doc, control)
    described = control["aria-describedby"].to_s.split.filter_map { |id| doc.at_css("##{id}") }
    body = choice_body(doc, control) || control
    readable = body.xpath(".//text()").select { |text| readable_by_screen_reader?(text.parent) }.map(&:text)
    [ accessible_name(doc, control), *described.map { |node| node.text }, *readable ].join(" ").squish
  end

  # Forms of the page that post to the creation of the sheet.
  def creation_forms(doc, party)
    doc.css("form").select do |form|
      form["method"].to_s.casecmp?("post") && form["action"].present? && URI(form["action"]).path == creation_path(party)
    end
  end

  # The control named « Créer ma fiche » anywhere in the main area, or nil.
  def create_control(doc)
    doc.css("main a, main button, main input[type='submit'], main [role='button']").find { |node| accessible_name(doc, node) == CREATE_LABEL }
  end

  # The enabled submitter of a creation form, or nil.
  def enabled_create_submitter(doc, party)
    creation_forms(doc, party).flat_map { |form| submitters_of(doc, form) }.find { |node| !node.key?("disabled") }
  end

  def submitters_of(doc, form)
    owned = form["id"].present? ? doc.css("[form='#{form['id']}']").to_a : []
    (form.css("button, input[type='submit']").to_a + owned).select do |node|
      (node.name == "button" && %w[submit].include?(node["type"] || "submit")) || (node.name == "input" && node["type"] == "submit")
    end
  end

  def summary_panel(doc)
    doc.css("aside").find { |node| SUMMARY_NAMES.include?(accessible_name(doc, node)) }
  end

  def summary_text(doc) = summary_panel(doc)&.text.to_s.squish

  # Submits the creation form of +doc+ as a browser without JavaScript would
  # (form-encoded fields of the form, the submitter included), the `name`
  # field of the form holding +typed_name+ as typed by the player.
  def submit_creation(doc, party, typed_name: DEFAULT_NAME)
    submitter = enabled_create_submitter(doc, party)
    raise RSpec::Expectations::ExpectationNotMetError, "no enabled « #{CREATE_LABEL} » submitter posting to the creation" unless submitter

    form = submitter["form"] ? doc.at_css("form##{submitter['form']}") : submitter.ancestors("form").first
    pairs = form_entries(doc, form, submitter).map { |key, value| key == "name" ? [ key, typed_name ] : [ key, value ] }
    post(URI(form["action"]).path, params: URI.encode_www_form(pairs),
                                   headers: HTML_HEADERS.merge("CONTENT_TYPE" => "application/x-www-form-urlencoded"))
  end

  # Form-encoded HTML submission of forged +params+ (no screen read before).
  def post_creation_html(party, params)
    post creation_path(party), params: params, headers: HTML_HEADERS
  end

  def creation_params(race:, job:, bonus:, points: FULL_POINTS, name: DEFAULT_NAME)
    { name: name, race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id,
      points: ZERO_POINTS.merge(points) }
  end

  # Path of the « Ma fiche » tab of +party+ as declared by the tab registry.
  def my_sheet_tab_path(party) = TabRegistry.find(:my_sheet, :player)&.path_for(party)
end

# The table of the step 4 specs: a race whose skill is « Perception », a job
# whose skill is « Survie », and the bonus skills of the pool.
RSpec.shared_context "étape compétence bonus" do
  include_context "table de création de fiche"
  include CharacterCreationStepThreeHelpers
  include CharacterCreationStepFourHelpers

  let!(:seer) { create(:race, universe: universe, name: "Veilleur", wisdom_modifier: 2, own_skill: "Perception") }
  let!(:ranger) { create(:job, universe: universe, name: "Coureur des bois", dexterity_modifier: 1, own_skill: "Survie") }
  let!(:insight) { create(:skill, name: "Perspicacité") }
  let!(:stealth) { create(:skill, name: "Discrétion") }

  def open_step4(**options) = open_screen(party, **step4_query(race: seer, job: ranger, **options))

  def current_step_name(doc) = stepper(doc)&.css("[aria-current='step']")&.first&.text.to_s.squish
end
