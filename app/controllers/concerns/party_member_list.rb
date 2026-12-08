# Members of the loaded party as rows for the "Partie" tabs. Accounts go
# through PublicAccountProjection: the e-mail is never loaded into a view.
module PartyMemberList
  extend ActiveSupport::Concern

  # One row of the members list: public projection of the account, role key and
  # whether the row is the signed-in user's own.
  Member = Data.define(:account, :role, :own)

  private

  # Game master first, then the players in order of arrival.
  def members
    memberships = party.party_memberships.includes(:user).order(:role, :id)
    memberships.map do |membership|
      Member.new(account: PublicAccountProjection.call(membership.user), role: membership.role,
                 own: membership.user_id == current_user.id)
    end
  end
end
