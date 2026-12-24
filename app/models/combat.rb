# Encounter of a party, started and ended by its game master. At most one
# combat per party is active (ended_at NULL), also enforced by a partial unique
# index. The participants follow the initiative order (position); the current
# participant is the one whose turn it is, and the round starts at 1. During the
# optional placement phase (placement true) nobody is current yet.
class Combat < ApplicationRecord
  belongs_to :party
  belongs_to :current_participant, class_name: "CombatParticipant", optional: true
  has_many :participants, -> { order(:position, :id) }, class_name: "CombatParticipant",
                                                       dependent: :destroy, inverse_of: :combat

  scope :active, -> { where(ended_at: nil) }

  # The active combat of +party+, or nil.
  def self.active_for(party) = active.find_by(party_id: party.id)

  def active? = ended_at.nil?

  # "placement" before the first turn when the game master asked for it, then "turns".
  def phase = placement? ? "placement" : "turns"
end
