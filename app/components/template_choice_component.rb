# One choice of the race / job steps of the sheet creation: a native submit
# button of the GET form (name = +field+, value = the record id), its state in
# aria-pressed. It shows the name, the origin badge, the non-null modifiers
# (bonus and malus) and the own skill. Values are read from the record, the
# browser computes nothing.
class TemplateChoiceComponent < ViewComponent::Base
  # +field+: "race_id" or "job_id". +skill_label+: already translated
  # ("Compétence raciale" / "Compétence de métier").
  def initialize(field:, record:, selected:, skill_label:)
    @field = field
    @record = record
    @selected = selected
    @skill_label = skill_label
    super()
  end

  attr_reader :record, :skill_label

  # Non-null modifiers as [characteristic label, value], in sheet order.
  def modifiers
    Rules::CharacterSheet::CHARACTERISTICS.filter_map do |key|
      value = record.public_send(:"#{key}_modifier")
      [ t("character_creation.characteristics.#{key}"), value ] unless value.zero?
    end
  end

  def button_options
    { type: "submit", name: @field, value: record.id, "aria-pressed": @selected.to_s,
      class: class_names("template-choice", "template-choice--selected": @selected) }
  end
end
