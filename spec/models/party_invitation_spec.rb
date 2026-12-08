require "rails_helper"

# Acceptance (ticket "Modele PartyInvitation"), criteria 2, 3, 4 and 5 at the
# model level. The contract is at the top of spec/factories/party_invitations.rb.
RSpec.describe "PartyInvitation", type: :model do
  def described_class = PartyInvitation

  let(:party) { create(:party) }
  let(:gm) { create(:user) }
  let(:invitee) { create(:user) }

  before { create(:party_membership, :game_master, party: party, user: gm) }

  def named(**attrs) = build(:party_invitation, party: party, creator: gm, invited_user: invitee, **attrs)
  def with_code(**attrs) = build(:party_invitation, :code, party: party, creator: gm, **attrs)
  def pending_key = described_class.states.keys.find { |key| key.match?(/pending|en_attente/) }

  describe "kind and invited account (criterion 2)" do
    it "accepts a nominative invitation with an invited account" do
      expect(named).to be_valid
    end

    it "refuses a nominative invitation without an invited account" do
      invitation = named(invited_user: nil)

      expect(invitation).not_to be_valid
      expect(invitation.errors[:invited_user]).to be_present
    end

    it "accepts a code invitation without an invited account" do
      expect(with_code).to be_valid
    end

    it "refuses a code invitation that carries an invited account" do
      invitation = with_code(invited_user: invitee)

      expect(invitation).not_to be_valid
      expect(invitation.errors[:invited_user]).to be_present
    end

    it "refuses to save an invalid invitation (no row is written)" do
      expect { named(invited_user: nil).save }.not_to change(described_class, :count)
    end

    it "refuses a creator who is not the game master of the party" do
      player = create(:user)
      create(:party_membership, :player, party: party, user: player)

      expect(named(creator: player, skip_gm_membership: true)).not_to be_valid
      expect(named(creator: create(:user), skip_gm_membership: true)).not_to be_valid
    end
  end

  describe "one pending nominative invitation per party and account (criterion 3)" do
    before { named.save! }

    it "refuses a second pending invitation for the same account and party" do
      expect(named).not_to be_valid
    end

    it "refuses it even when the validation is bypassed (unique index)" do
      attributes = described_class.last.attributes.except("id")

      expect { described_class.insert_all!([ attributes ]) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows a new invitation once the previous one is no longer pending" do
      described_class.last.update!(state: described_class.states.keys.find { |key| key.match?(/declined|refusee/) })

      expect(named).to be_valid
    end

    it "allows the same account to be invited to another party" do
      other = create(:party)

      expect(build(:party_invitation, party: other, invited_user: invitee)).to be_valid
    end

    it "allows another account to be invited to the same party" do
      expect(named(invited_user: create(:user))).to be_valid
    end
  end

  describe "party code (criterion 4)" do
    def issue(for_party = party, by = gm) = described_class.issue_code(party: for_party, creator: by)
    def active_codes(for_party = party) = described_class.where(party: for_party, state: pending_key).where.not(code: nil)

    it "creates a pending code invitation without invited account" do
      invitation = issue

      expect(invitation).to be_persisted
      expect(invitation.invited_user).to be_nil
      expect(invitation.code).to be_present
      expect(invitation.state).to eq(pending_key)
    end

    it "revokes the previous code when a new one is generated, one active code remains" do
      first = issue
      second = issue

      expect(active_codes.pluck(:code)).to eq([ second.code ])
      expect(first.reload.state).to match(/revoked|revoquee/)
    end

    it "does not touch the active code of another party" do
      other_party = create(:party)
      other_gm = create(:user)
      create(:party_membership, :game_master, party: other_party, user: other_gm)
      other_code = issue(other_party, other_gm)

      issue

      expect(other_code.reload.state).to eq(pending_key)
    end

    it "refuses a second active code for the same party even by direct insertion (unique index)" do
      issue
      attributes = active_codes.first.attributes.except("id").merge("code" => SecureRandom.alphanumeric(16))

      expect { described_class.insert_all!([ attributes ]) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "refuses two invitations with the same code, even revoked" do
      first = issue
      attributes = first.attributes.except("id")

      expect { described_class.insert_all!([ attributes ]) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "generates distinct, long codes unrelated to the party name or identifier" do
      named_party = create(:party, name: "Zorglub")
      create(:party_membership, :game_master, party: named_party, user: gm)
      codes = Array.new(30) { issue(named_party).code }

      expect(codes.uniq.size).to eq(30)
      expect(codes).to all(satisfy { |code| code.length >= 10 })
      expect(codes).to all(satisfy { |code| !code.downcase.include?("zorglub") && !code.include?(named_party.id.to_s * 2) })
    end

    it "draws the code from a cryptographic source, not from the seedable Ruby generator" do
      Kernel.srand(1234)
      first = issue.code
      other_gm = create(:user)
      other_party = create(:party)
      create(:party_membership, :game_master, party: other_party, user: other_gm)
      Kernel.srand(1234)
      second = issue(other_party, other_gm).code

      expect(first).not_to eq(second)
    end
  end

  describe "no e-mail address leaves the invitation (criterion 5)" do
    it "never serializes the e-mail of the creator or of the invited account" do
      invitation = named.tap(&:save!)

      [ invitation.as_json.to_json, invitation.to_json ].each do |json|
        expect(json).not_to include(gm.email)
        expect(json).not_to include(invitee.email)
      end
    end
  end
end
