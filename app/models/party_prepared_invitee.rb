# One account of the guest list prepared by the game master when creating a
# party. Only a list: no invitation, no e-mail, no broadcast. It is emptied
# entry by entry, when the game master invites the person or removes it.
class PartyPreparedInvitee < ApplicationRecord
  # Bound of the list, checked at the creation of the party.
  MAX = 10

  belongs_to :party
  belongs_to :user

  validates :user_id, uniqueness: { scope: :party_id }
end
