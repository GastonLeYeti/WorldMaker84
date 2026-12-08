require "rails_helper"

# Developer specs of the AccountDeletion command (the acceptance specs live in
# spec/requests/profile/account_deletion_spec.rb).
RSpec.describe AccountDeletion do
  let(:user) { create(:user, pseudo: "Gaston", email: "gaston@example.test") }
  let(:clock) { class_double(Time, now: Time.utc(2026, 10, 16, 10, 0, 0)) }

  def delete_with(confirmation) = described_class.new(user, clock: clock).call(confirmation)

  it "refuses a confirmation that is not a string, without writing anything" do
    before = user.reload.attributes

    [ [ "supprimer" ], { "0" => "supprimer" }, nil ].each do |value|
      expect(delete_with(value).status).to eq(:not_confirmed)
    end
    expect(user.reload.attributes).to eq(before)
  end

  it "stamps the deletion in UTC and keeps the account from authenticating again" do
    expect(delete_with("supprimer")).to be_deleted

    user.reload
    expect(user.deleted_at).to eq(Time.utc(2026, 10, 16, 10, 0, 0))
    expect(user).to be_deleted
    expect(user.active_for_authentication?).to be(false)
    expect(user.inactive_message).to eq(:invalid)
  end

  it "erases the notification settings and revokes the answer links of the account" do
    create(:notification_preference, user: user)
    game_session = create(:game_session)
    membership = create(:party_membership, :player, party: game_session.party, user: user)
    status = GameSessionResponseToken.statuses.keys.first
    GameSessionResponseToken.issue(game_session: game_session, party_membership: membership, status: status)

    delete_with("supprimer")

    expect(NotificationPreference.where(user_id: user.id)).to be_empty
    expect(GameSessionResponseToken.where(party_membership_id: membership.id)).to be_empty
    expect(PartyMembership.exists?(membership.id)).to be(true)
  end

  it "keeps an account leading a party that is not closed untouched" do
    create(:party_membership, :game_master, party: create(:party, :ready), user: user)
    before = user.reload.attributes

    expect(delete_with("supprimer").status).to eq(:leads_active_party)
    expect(user.reload.attributes).to eq(before)
  end
end
