# One skill of the global pool at step 4 of the sheet creation: a native submit
# button of the GET form (name = bonus_skill_id, value = the skill id), its state
# in aria-pressed. A skill already acquired by the race or the job is disabled,
# struck through, and states its reason in its own text, so a screen reader
# reads it with the name. Presentation only: the server decides what is acquired.
class SkillChoiceComponent < ViewComponent::Base
  # +acquired+: :racial, :job or nil.
  def initialize(skill:, selected:, acquired: nil)
    @skill = skill
    @selected = selected
    @acquired = acquired
    super()
  end

  attr_reader :skill, :acquired

  def selected? = @selected

  def reason = (t("character_creation.acquired.#{@acquired}") if @acquired)

  def button_options
    { type: "submit", name: "bonus_skill_id", value: skill.id, disabled: @acquired.present?, "aria-pressed": @selected.to_s,
      class: class_names("skill-choice", "skill-choice--chosen": @selected, "skill-choice--acquired": @acquired.present?) }
  end
end
