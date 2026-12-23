# Navigation and display of the party creation screen. Only the choice the
# controller validated (@choice) travels in the paths, never a raw parameter.
module PartiesHelper
  # Value of the universe_id query parameter of the current choice, nil for none.
  def creation_choice_value
    @choice.is_a?(Universe) ? @choice.id : @choice
  end

  # Path of a step of the screen, carrying the current choice and guest list.
  def creation_step_path(number)
    new_party_path(step: (number if number > 1), universe_id: creation_choice_value, invitee_ids: @invitee_ids.presence)
  end

  # { step number => path } of the steps already reachable: the first one
  # always, the next ones once a universe is chosen.
  def creation_stepper_links
    links = { 1 => creation_step_path(1) }
    return links unless @choice

    links.merge(2 => creation_step_path(2), 3 => creation_step_path(3))
  end

  # Two letters standing for a universe in its tile (decorative sigil): the
  # initials of its first two words, or its first two letters.
  def universe_monogram(name)
    words = name.to_s.split(%r{[\s/-]+}).reject(&:empty?)
    (words.size > 1 ? words.first(2).map { |word| word[0] }.join : name.to_s[0, 2]).upcase
  end

  # Written reason shown next to « Continuer » when it is disabled.
  def creation_continue_note
    t("parties.new.continue_needs_universe") unless @choice
  end

  # Number of NPCs generated for +size+ (a Party size key).
  def creation_npc_count(size) = Party::NPC_COUNTS.fetch(size.to_s, Party::NPC_COUNTS["medium"])

  # Entry of the calibration form for +field+: the refused entry when the
  # form comes back, else +default+.
  def calibration_entry(field, default = nil)
    @entries.key?(field.to_s) ? @entries[field.to_s] : default
  end

  # Messages of the guest list, written near the field by the party-guests
  # controller, which fills the placeholders left as they are here.
  def guest_list_messages
    refusals = %i[unknown self rate_limited].index_with do |key|
      t("parties.prepared_invitees.errors.#{key}", readable_id: "%{readable_id}")
    end
    screen = %i[blank format duplicate full failed added removed].index_with do |key|
      t("parties.new.players.messages.#{key}", readable_id: "%{readable_id}", pseudo: "%{pseudo}")
    end
    refusals.merge(screen, remove: t("parties.new.players.remove", pseudo: "%{pseudo}"),
                           count: t("parties.new.players.list.count", count: "%{count}", max: PartyPreparedInvitee::MAX))
  end

  # Whether the « Tout » switch of +section+ (:weapons or :creatures) is on.
  def calibration_all?(section) = calibration_entry("#{section}_all") == "1"
end
