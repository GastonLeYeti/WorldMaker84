# "Aperçu de la fiche" panel of the sheet creation: the chosen race and job,
# the six decomposed characteristics and the skills of the sheet. Pure
# presentation of a Rules::CharacterSheet::Result computed on the server: it
# is a convenience, never a source of truth. No hit points nor defence (not
# arbitrated).
class SheetPreviewComponent < ViewComponent::Base
  TITLE_ID = "sheet-preview-title".freeze

  # +race+ / +job+: the chosen records, nil while not chosen.
  def initialize(sheet:, race:, job:)
    @sheet = sheet
    @race = race
    @job = job
    super()
  end

  attr_reader :sheet

  def race_name = @race&.name || t("character_creation.preview.race_missing")

  def job_name = @job&.name || t("character_creation.preview.job_missing")

  # Skills of the sheet (racial, job, then the bonus once chosen), with their origin label.
  def skills
    sheet.skills.filter_map do |skill|
      [ t("character_creation.preview.origins.#{skill[:origin]}"), skill[:name] ] if skill[:name].present?
    end
  end
end
