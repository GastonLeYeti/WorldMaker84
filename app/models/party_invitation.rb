# Invitation to a party, created by its game master. Either nominative (targets
# an account by its readable identifier) or by a shareable party code; both
# coexist. Accepting and the 10-player limit belong to later tickets.
class PartyInvitation < ApplicationRecord
  CODE_LENGTH = 16

  belongs_to :party
  belongs_to :creator, class_name: "User"
  belongs_to :invited_user, class_name: "User", optional: true

  enum :kind, { nominative: 0, code: 1 }, validate: true, prefix: :kind
  enum :state, { pending: 0, accepted: 1, declined: 2, revoked: 3 }, validate: true

  validate :invited_user_matches_kind
  validate :creator_is_game_master
  validate :single_pending_nominative, if: -> { kind_nominative? && pending? && invited_user_id }

  # Issues the single active code of a party: the previous one is revoked in the
  # same transaction. The code comes from SecureRandom (OS CSPRNG), never from
  # the seedable Ruby generator, and has no link with the party.
  def self.issue_code(party:, creator:)
    party.with_lock do
      revoke_pending_codes(party)
      create!(party: party, creator: creator, kind: :code, state: :pending, code: SecureRandom.alphanumeric(CODE_LENGTH))
    end
  end

  # Revokes the pending code of +party+, if any. Returns the number revoked.
  def self.revoke_pending_codes(party)
    where(party_id: party.id, kind: :code, state: :pending).update_all(state: states[:revoked], updated_at: Time.current)
  end

  # The pending code of +party+, or nil.
  def self.active_code_of(party) = find_by(party_id: party.id, kind: :code, state: :pending)

  # Defense in depth: the record carries no e-mail, and whatever is serialized
  # is limited to a whitelist.
  def serializable_hash(_options = nil)
    super(only: %i[id party_id kind state created_at])
  end

  private

  def invited_user_matches_kind
    errors.add(:invited_user, :blank) if kind_nominative? && invited_user_id.nil?
    errors.add(:invited_user, :present) if kind_code? && invited_user_id.present?
  end

  def creator_is_game_master
    return if party.nil? || creator.nil? || party.role_of(creator) == "gm"

    errors.add(:creator, :invalid)
  end

  def single_pending_nominative
    others = self.class.kind_nominative.pending.where(party_id: party_id, invited_user_id: invited_user_id).where.not(id: id)
    errors.add(:invited_user, :taken) if others.exists?
  end
end
