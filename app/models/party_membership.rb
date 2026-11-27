# Link between an account and a party; carries the contextual role.
class PartyMembership < ApplicationRecord
  MAX_PLAYERS = 10

  belongs_to :user
  belongs_to :party
  has_many :game_session_attendances, dependent: :restrict_with_error
  # Answer links are credentials, not history: they go away with the membership.
  has_many :game_session_response_tokens, dependent: :delete_all

  enum :role, { gm: 0, player: 1 }, validate: true

  validates :role, presence: true
  validates :user_id, uniqueness: { scope: :party_id }
  validates :role, uniqueness: { scope: :party_id }, if: :gm?
  validate :players_within_limit, if: -> { player? && party }

  private

  # The game master is not counted: a party holds at most MAX_PLAYERS players.
  def players_within_limit
    others = party.party_memberships.player.where.not(id: id)
    errors.add(:base, :too_many_players, count: MAX_PLAYERS) if others.count >= MAX_PLAYERS
  end
end
