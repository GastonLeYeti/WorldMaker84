require "rails_helper"

# Acceptance (Trello qq4i8wcL "Modèle Skill"), criteria 1 (policy side), 2
# (policy side) and 5. The contract is at the top of spec/factories/skills.rb.
RSpec.describe "SkillPolicy", type: :model do
  let(:universe_a) { create(:universe, name: "Valmorne d'Alice") }
  let(:universe_b) { create(:universe, name: "Brumes de Bastien") }
  let(:gm_a) { universe_a.owner }
  let(:gm_b) { universe_b.owner }
  let(:player) do
    create(:user).tap do |account|
      party = create(:party)
      create(:party_membership, :game_master, party: party, user: gm_a)
      create(:party_membership, :player, party: party, user: account)
    end
  end
  let!(:pool) { [ create(:skill, name: "Perception"), create(:skill, name: "Stealth", description: "Hide.") ] }

  def policy(user, record) = SkillPolicy.new(user, record)
  def scope_for(user) = SkillPolicy::Scope.new(user, Skill).resolve
  def writes(user, record) = %i[create? update? destroy?].index_with { |right| policy(user, record).public_send(right) }

  it "is the policy Pundit resolves for a Skill and for the Skill class" do
    expect(Pundit.policy!(gm_a, pool.first)).to be_a(SkillPolicy)
    expect(Pundit.policy!(gm_a, Skill)).to be_a(SkillPolicy)
  end

  describe "criterion 1: given a signed-in account (game master or player), when it tries to create, " \
           "update or destroy a skill of the pool through the policy, then it is refused and the pool " \
           "stays unchanged (no administration role exists)" do
    it "denies create?, update? and destroy? to a game master, on a skill and on a new one" do
      expect(writes(gm_a, pool.first)).to eq(create?: false, update?: false, destroy?: false)
      expect(writes(gm_a, Skill.new(name: "Forged"))).to eq(create?: false, update?: false, destroy?: false)
    end

    it "denies create?, update? and destroy? to a player" do
      expect(writes(player, pool.first)).to eq(create?: false, update?: false, destroy?: false)
    end

    it "denies create?, update? and destroy? to an account without any party nor universe" do
      expect(writes(create(:user), pool.last)).to eq(create?: false, update?: false, destroy?: false)
    end

    it "raises Pundit::NotAuthorizedError on authorize for every write, for a game master" do
      %i[create? update? destroy?].each do |right|
        expect { Pundit.authorize(gm_a, pool.first, right) }.to raise_error(Pundit::NotAuthorizedError)
      end
    end

    it "leaves the pool unchanged after the refusals" do
      before = Skill.order(:id).map(&:attributes)
      %i[create? update? destroy?].each { |right| policy(gm_a, pool.first).public_send(right) }

      expect(Skill.order(:id).map(&:attributes)).to eq(before)
    end

    it "has no administration role on accounts that could open the writes" do
      expect(User.column_names.grep(/\A(admin|is_admin|role|roles|superuser|staff)\z/)).to eq([])
    end
  end

  describe "criterion 2 (policy side): given an anonymous visitor, when he tries to read the pool of " \
           "skills, then he gets no skill" do
    it "denies every right to a visitor, without raising" do
      rights = %i[index? show? create? update? destroy?].index_with { |right| policy(nil, pool.first).public_send(right) }

      expect(rights.values).to all(be(false))
    end

    it "resolves an empty scope for a visitor, without raising" do
      expect { scope_for(nil).to_a }.not_to raise_error
      expect(scope_for(nil).to_a).to eq([])
    end
  end

  describe "criterion 5: given two game masters of two different universes, when each reads the pool, " \
           "then both get exactly the same list of skills, independent of their universe" do
    it "gives index? and show? to any signed-in account" do
      [ gm_a, gm_b, player, create(:user) ].each do |account|
        expect(policy(account, Skill).index?).to be(true)
        expect(policy(account, pool.first).show?).to be(true)
      end
    end

    it "resolves the whole pool for each game master, the same list for both" do
      expect(scope_for(gm_a).to_a).to match_array(pool)
      expect(scope_for(gm_b).to_a).to match_array(scope_for(gm_a).to_a)
    end

    it "resolves the same whole pool for a player and for an account without any universe" do
      expect(scope_for(player).to_a).to match_array(pool)
      expect(scope_for(create(:user)).to_a).to match_array(pool)
    end
  end
end
