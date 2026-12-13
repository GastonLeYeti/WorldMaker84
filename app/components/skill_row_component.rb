# Row of a skill: its name, its origin badge (Raciale / Métier / Bonus) and,
# in the read-only skill pool, who took it. Meant for a <ul class="ds-list">.
class SkillRowComponent < ViewComponent::Base
  ORIGINS = %i[race job bonus].freeze
  ORIGIN_TONES = { race: :accent, job: :neutral, bonus: :success }.freeze

  # +origin+: nil in the pool (the skill belongs to no sheet there);
  # +holders+: names of the characters of the party who took it.
  def initialize(name:, origin: nil, holders: nil)
    raise ArgumentError, "unknown origin #{origin.inspect}" if origin && !ORIGINS.include?(origin)

    @name = name
    @origin = origin
    @holders = holders
    super()
  end

  def call
    tag.li(class: "ds-list-row ds-skill-row") do
      safe_join([ tag.div(text_block), (render(ChipComponent.new(tone: ORIGIN_TONES.fetch(@origin))) { t("library_sheet.skill.origin.#{@origin}") } if @origin) ].compact)
    end
  end

  private

  def text_block
    safe_join([ tag.div(@name, class: "ds-list-row__title"), (tag.div(holders_text, class: "ds-list-row__detail") unless @holders.nil?) ].compact)
  end

  def holders_text
    @holders.empty? ? t("library_sheet.skill.nobody") : t("library_sheet.skill.taken_by", names: @holders.to_sentence)
  end
end
