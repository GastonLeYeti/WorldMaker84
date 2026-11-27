# Helpers for the Party / PartyMembership specs. Models are only referenced
# inside methods, so that an absent model makes the examples fail (feature
# absent) instead of breaking the suite load.
#
# Contract asked of the developer (stated in the ticket comment):
# - `PartyMembership` declares an enum `role` with exactly two keys, the
#   game master ("gm", "mj" or "game_master") and the player ("player" or
#   "joueur");
# - `Party#role_of(user)` returns the role key of the user's membership, or
#   nil when the user has no membership in the party.
module PartyMembershipHelpers
  def gm_role
    PartyMembership.roles.keys.find { |key| key.match?(/\A(gm|mj|game_master)\z/) }
  end

  def player_role
    PartyMembership.roles.keys.find { |key| key.match?(/\A(player|joueur)\z/) }
  end

  def create_account(index = 0)
    User.create!(pseudo: "Player#{index}", email: "account#{index}-#{SecureRandom.hex(3)}@example.com",
                 password: "correct horse battery staple")
  end

  def create_party(name = "Campaign")
    FactoryBot.create(:party, name: name)
  end

  def join(party, user, role)
    PartyMembership.create!(party: party, user: user, role: role)
  end

  def fill_with_players(party, count)
    count.times { join(party, create_account, player_role) }
  end

  # True when attempting the block is refused by validation (record invalid,
  # unsaved) or by the model/enum guard (ArgumentError).
  def refused_by_model?
    result = yield
    result.respond_to?(:persisted?) ? !result.persisted? : result == false
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved, ArgumentError
    true
  end

  # Direct SQL insertion, bypassing every model validation: only database
  # constraints can refuse it.
  def insert_membership_sql(party_id:, user_id:, role_value:)
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      INSERT INTO party_memberships (party_id, user_id, role, created_at, updated_at)
      VALUES (#{connection.quote(party_id)}, #{connection.quote(user_id)}, #{connection.quote(role_value)}, NOW(), NOW())
    SQL
  end

  # Value stored in the database for a role key (string or integer enum).
  def stored_role(key)
    PartyMembership.roles.fetch(key)
  end

  def arbitrary_stored_role
    PartyMembership.columns_hash["role"].type == :integer ? 99 : "wizard"
  end
end

RSpec.configure { |config| config.include PartyMembershipHelpers, type: :party_model }
