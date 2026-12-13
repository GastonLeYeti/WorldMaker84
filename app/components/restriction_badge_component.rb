# Restriction of an object by race and job: « Libre », or the names it is
# reserved to (« Elfe, Demi-elfe »), or a count (« 4 métiers », « Races ·
# Métiers ») when the names would not fit. The rule is an OR: meeting either
# the race list or the job list is enough. The visible text is short; the
# accessible name states the complete rule after it, so it always starts with
# the visible words (WCAG 2.5.3). The server decides who may equip; this badge
# only writes the rule.
class RestrictionBadgeComponent < ViewComponent::Base
  MAX_NAMES = 2

  def initialize(races: [], jobs: [])
    @races = races.to_a
    @jobs = jobs.to_a
    super()
  end

  def free? = @races.empty? && @jobs.empty?

  def visible_text
    return t("library_sheet.restriction.free") if free?
    return t("library_sheet.restriction.mixed") if @races.any? && @jobs.any?

    names = @races.presence || @jobs
    return names.to_sentence(two_words_connector: ", ", last_word_connector: ", ") if names.size <= MAX_NAMES

    t(@races.any? ? "library_sheet.restriction.races" : "library_sheet.restriction.jobs", count: names.size)
  end

  # The complete rule, spoken after the visible words.
  def rule
    return t("library_sheet.restriction.rule_free") if free?

    races = @races.to_sentence(two_words_connector: ", ", last_word_connector: ", ")
    jobs = @jobs.to_sentence(two_words_connector: ", ", last_word_connector: ", ")
    return t("library_sheet.restriction.rule_races", races: races) if @jobs.empty?
    return t("library_sheet.restriction.rule_jobs", jobs: jobs) if @races.empty?

    t("library_sheet.restriction.rule_either", races: races, jobs: jobs)
  end

  def call
    tag.span(class: class_names("ds-restriction", "ds-restriction--free": free?)) do
      safe_join([ render(IconComponent.new(name: free? ? :globe : :lock)),
                  tag.span(visible_text),
                  tag.span(", #{rule}", class: "ds-visually-hidden") ])
    end
  end
end
