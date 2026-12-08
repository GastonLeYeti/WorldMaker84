# Helpers for step 3 « Caractéristiques » of the sheet creation screen
# (Trello UqBWKWQf), on top of CharacterCreationScreenHelpers.
#
# Contract fixed by the acceptance specs:
# - same route and access as steps 1 and 2: `GET /parties/:party_id/characters/new`
#   with `step=3`, `race_id`, `job_id` and `points[<key>]` (strength,
#   dexterity, constitution, intelligence, wisdom, charisma; a missing key
#   counts as 0). The server renders every value through
#   Rules::CharacterSheet.call(..., points: { <key symbol> => Integer });
#   a negative, non-integer or over-budget spread (total above 6) is never
#   displayed nor passed to the computation;
# - step 3 is reachable once a race and a job are chosen: at step 2 the
#   « Continuer » control (link or button) leads to step 3; at step 3,
#   « Retour » leads to step 2. Both carry the spread points, as do the job
#   choices of step 2, so the spread survives a change of job;
# - step 3 shows, outside the « Aperçu de la fiche » panel, one element
#   `[data-characteristic="<key>"]` per characteristic, whose text holds the
#   French name, the total and the decomposition "Base 10 · Race +N ·
#   Métier +N · Points +N" (same writing as the preview), and its two
#   controls: real `<button>` named "Retirer un point en <Nom>" and
#   "Ajouter un point en <Nom>" (labels of the planche). An enabled control
#   submits the GET form of the screen (no JS needed): it is named
#   `points[<key>]` with the new number of points of its characteristic as
#   value, and its form carries step, race_id, job_id and the points of the
#   other characteristics. A control that cannot act is `disabled`;
# - the counter « N points sur 6 à répartir » (planche) sits in a live region
#   (`aria-live` or `role="status"`);
# - while points remain, « Continuer » is disabled (a `<button disabled>`,
#   or an `aria-disabled="true"` element without href) and the reason
#   « N point(s) restant(s) à répartir » is written in the same footer, as
#   text a screen reader reads (never aria-hidden). Asking for step 4 with
#   points left renders step 3.
module CharacterCreationStepThreeHelpers
  ADD_LABEL = "Ajouter un point en %s".freeze
  REMOVE_LABEL = "Retirer un point en %s".freeze

  # The step 3 tile of +key+: the [data-characteristic] element of the main
  # area that is not inside the preview panel.
  def allocation_tile(doc, key)
    panel = preview_panel(doc)
    doc.css("main [data-characteristic='#{key}']").find { |node| panel.nil? || !node.ancestors.include?(panel) }
  end

  def allocation_text(doc, key) = allocation_tile(doc, key)&.text.to_s.squish

  # The control (+:add+ or +:remove+) of +key+, found by its accessible name.
  def point_control(doc, key, direction)
    label = format(direction == :add ? ADD_LABEL : REMOVE_LABEL, CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.fetch(key))
    control = doc.css("main button, main a, main input, main [role='button']").find { |node| accessible_name(doc, node) == label }
    return control if control

    raise RSpec::Expectations::ExpectationNotMetError, "no control named « #{label} » on the screen"
  end

  # The link or button of the main area whose accessible name is +name+.
  def control_named(doc, name)
    control = doc.css("main a, main button").find { |node| accessible_name(doc, node) == name }
    return control if control

    raise RSpec::Expectations::ExpectationNotMetError, "no control named « #{name} » on the screen"
  end

  def disabled_control?(node)
    (node.name == "button" && node.key?("disabled")) || (node["aria-disabled"] == "true" && !node.key?("href"))
  end

  # Points shown by a decomposition text ("Points +3", "Points 0", "Points −1").
  def shown_points(text)
    raw = text.to_s[/Points\s*([+#{CharacterCreationScreenHelpers::MINUS}-]?\d+)/, 1]
    raw&.tr(CharacterCreationScreenHelpers::MINUS, "-")&.to_i
  end

  def live_regions(doc) = doc.css("main [aria-live], main [role='status']")

  def readable_by_screen_reader?(node)
    ([ node ] + node.ancestors.to_a).none? { |n| n.is_a?(Nokogiri::XML::Element) && (n["aria-hidden"] == "true" || n.key?("hidden")) }
  end

  # The innermost element of +scope+ whose text holds +text+.
  def element_with_text(scope, text)
    scope.xpath(".//*[contains(normalize-space(.), #{xpath_literal(text)})]").reject { |node| %w[script style].include?(node.name) }.last
  end

  def xpath_literal(text) = text.include?("'") ? "concat('#{text.split("'").join("', \"'\", '")}')" : "'#{text}'"

  # Acts as the browser would without JavaScript: a link is followed, a
  # button submits its GET form with its own name and value.
  def activate(_doc, control)
    doc = control.document
    expect(disabled_control?(control)).to be(false), "« #{accessible_name(doc, control)} » is disabled"
    return get(control["href"]) if control.name == "a"

    submit_with(doc, control)
  end

  def submit_with(doc, button)
    form = button["form"] ? doc.at_css("form##{button['form']}") : button.ancestors("form").first
    raise RSpec::Expectations::ExpectationNotMetError, "« #{accessible_name(doc, button)} » belongs to no form" unless form

    method = (button["formmethod"] || form["method"] || "get").downcase
    expect(method).to eq("get"), "the creation screen is a GET form"
    action = button["formaction"].presence || form["action"]
    get("#{URI(action).path}?#{URI.encode_www_form(form_entries(doc, form, button))}")
  end

  # [name, value] pairs of +form+ in tree order, the submitter at its place.
  def form_entries(doc, form, submitter)
    fields = form.css("input[name], select[name], textarea[name], button[name]").to_a
    fields += doc.css("[form='#{form['id']}'][name]").to_a if form["id"].present?
    fields.filter_map do |node|
      next if node.key?("disabled")
      next [ node["name"], node["value"].to_s ] if node == submitter
      next if node.name == "button" || %w[submit button image reset].include?(node["type"])
      next if %w[radio checkbox].include?(node["type"]) && !node.key?("checked")

      [ node["name"], node.name == "select" ? node.at_css("option[selected]")&.[]("value").to_s : node["value"].to_s ]
    end
  end
end
