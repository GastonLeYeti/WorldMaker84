# Navigation and display of the party creation screen. Only the choice the
# controller validated (@choice) travels in the paths, never a raw parameter.
module PartiesHelper
  # Value of the universe_id query parameter of the current choice, nil for none.
  def creation_choice_value
    @choice.is_a?(Universe) ? @choice.id : @choice
  end

  # Path of a step of the screen, carrying the current choice.
  def creation_step_path(number)
    new_party_path(step: (number if number > 1), universe_id: creation_choice_value)
  end

  # { step number => path } of the steps already reachable: the first one
  # always, the second one once a universe is chosen. The third is not
  # delivered yet.
  def creation_stepper_links
    links = { 1 => creation_step_path(1) }
    links[2] = creation_step_path(2) if @choice
    links
  end

  # Two letters standing for a universe in its tile (decorative sigil): the
  # initials of its first two words, or its first two letters.
  def universe_monogram(name)
    words = name.to_s.split(%r{[\s/-]+}).reject(&:empty?)
    (words.size > 1 ? words.first(2).map { |word| word[0] }.join : name.to_s[0, 2]).upcase
  end

  # "3 races · 2 métiers · 4 armes" of an own universe.
  def universe_counts(counts)
    [ t("parties.new.counts.races", count: counts[:races]),
      t("parties.new.counts.jobs", count: counts[:jobs]),
      t("parties.new.counts.armories", count: counts[:armories]) ].join(" · ")
  end

  # Written reason shown next to « Continuer » when it is disabled.
  def creation_continue_note
    return t("parties.new.continue_needs_universe") unless @choice
    return t("parties.new.continue_unavailable") if @step == 2

    nil
  end
end
