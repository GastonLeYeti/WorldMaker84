require "rails_helper"

# Acceptance (ticket "Modèle Party + PartyMembership minimal"): the role lives
# on the membership; one GM per party, one membership per account and party,
# at most 10 players. Every invariant is checked through the model AND through
# direct SQL insertion (database constraints).
RSpec.describe "PartyMembership", type: :party_model do
  let(:party) { create_party }
  let(:gm) { create_account }

  describe "the role is carried by the membership, never by the account" do
    it "adds no role column to users" do
      expect(User.column_names.grep(/role|\bmj\b|\bgm\b|game_master|player|admin/i)).to be_empty
    end

    it "stores the role on party_memberships" do
      expect(PartyMembership.column_names).to include("role")
    end

    it "defines exactly two roles: game master and player" do
      expect(PartyMembership.roles.keys.length).to eq(2)
      expect(gm_role).not_to be_nil
      expect(player_role).not_to be_nil
    end
  end

  describe "a single game master per party" do
    before { join(party, gm, gm_role) }

    it "refuses, through the model, a second game master" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: create_account, role: gm_role) }).to be(true)
    end

    it "keeps one game master after the refused attempt" do
      PartyMembership.create(party: party, user: create_account, role: gm_role)

      expect(party.party_memberships.where(role: gm_role).count).to eq(1)
    end

    it "refuses, through direct SQL insertion, a second game master (constraint violation)" do
      expect do
        insert_membership_sql(party_id: party.id, user_id: create_account.id, role_value: stored_role(gm_role))
      end.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "accepts the same account as game master of another party" do
      other_party = create_party("Other")

      expect(join(other_party, gm, gm_role)).to be_persisted
    end
  end

  describe "a single membership per account and party" do
    let(:player) { create_account }

    before { join(party, player, player_role) }

    it "refuses, through the model, a second membership of the same account in the party" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: player, role: player_role) }).to be(true)
    end

    it "refuses it even with another role (a game master cannot also play)" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: player, role: gm_role) }).to be(true)
    end

    it "refuses, through direct SQL insertion, a second membership (constraint violation)" do
      expect do
        insert_membership_sql(party_id: party.id, user_id: player.id, role_value: stored_role(player_role))
      end.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "keeps a single membership after the refused attempts" do
      PartyMembership.create(party: party, user: player, role: player_role)

      expect(PartyMembership.where(party: party, user: player).count).to eq(1)
    end
  end

  describe "a role that is neither game master nor player" do
    it "is refused through the model for an arbitrary value" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: create_account, role: "wizard") }).to be(true)
    end

    it "is refused through the model for an empty value" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: create_account, role: "") }).to be(true)
    end

    it "is refused through the model for a missing value" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: create_account, role: nil) }).to be(true)
    end

    it "is refused by the database for an arbitrary value (direct SQL insertion)" do
      expect do
        insert_membership_sql(party_id: party.id, user_id: create_account.id, role_value: arbitrary_stored_role)
      end.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "is refused by the database when the role is NULL (direct SQL insertion)" do
      expect do
        insert_membership_sql(party_id: party.id, user_id: create_account.id, role_value: nil)
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "at most 10 players next to the game master" do
    before do
      join(party, gm, gm_role)
      fill_with_players(party, 10)
    end

    it "accepts the 10th player (the game master is not counted)" do
      expect(party.party_memberships.where(role: player_role).count).to eq(10)
    end

    it "refuses an 11th player" do
      expect(refused_by_model? { PartyMembership.create(party: party, user: create_account, role: player_role) }).to be(true)
    end

    it "still counts 10 players after the refused addition" do
      PartyMembership.create(party: party, user: create_account, role: player_role)

      expect(party.party_memberships.where(role: player_role).count).to eq(10)
    end

    it "does not count the players of another party" do
      other_party = create_party("Other")

      expect(join(other_party, create_account, player_role)).to be_persisted
    end
  end

  describe "referential integrity" do
    it "refuses a membership without a party (database constraint)" do
      expect do
        insert_membership_sql(party_id: 0, user_id: create_account.id, role_value: stored_role(player_role))
      end.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "refuses a membership without an account (database constraint)" do
      expect do
        insert_membership_sql(party_id: party.id, user_id: 0, role_value: stored_role(player_role))
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end
