require "rails_helper"

# Acceptance (Trello DHJZ3YGp "Armory : attributs d'arme"), criterion 3: the
# walls of the universe also protect the new weapon attributes. Contract:
# spec/factories/armories.rb.
RSpec.describe "ArmoryPolicy on weapon attributes", type: :model do
  let(:policy_class) { "ArmoryPolicy".constantize }
  let(:armory_class) { "Armory".constantize }
  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let(:universe_a) { create(:universe, owner: gm_a) }
  let(:universe_b) { create(:universe, owner: gm_b) }
  let(:official) { create(:universe, :official) }
  let(:weapon_attributes) { %w[kind range_type damage range rarity area_shape area_size] }
  let(:new_values) do
    { kind: "power", range_type: "area", damage: "2d8+2", range: 20, rarity: "legendary", area_shape: "cone", area_size: 3 }
  end

  def create_weapon(universe)
    create(:armory, universe: universe, kind: "ranged", range_type: "targeted", damage: "1d8", range: 12,
                    rarity: "rare")
  end

  def stored_weapon_attributes(armory) = armory_class.find(armory.id).attributes.slice(*weapon_attributes)

  shared_examples "a refused change of the weapon attributes" do
    it "refuses the update by Pundit, as for the existing attributes, and leaves the row unchanged" do
      before = stored_weapon_attributes(armory)
      armory.assign_attributes(new_values)

      expect { Pundit.authorize(gm_a, armory, :update?) }.to raise_error(Pundit::NotAuthorizedError)
      expect(stored_weapon_attributes(armory)).to eq(before)
    end
  end

  describe "criterion 3: given an official universe, when a game master tries to change the new attributes " \
           "of one of its weapons" do
    let(:armory) { create_weapon(official) }

    it_behaves_like "a refused change of the weapon attributes"
  end

  describe "criterion 3: given the own universe of another game master, when game master A tries to change " \
           "the new attributes of one of its weapons" do
    let(:armory) { create_weapon(universe_b) }

    it_behaves_like "a refused change of the weapon attributes"

    it "keeps the weapon out of the scope of game master A, so a forged id is not found" do
      scope = policy_class::Scope.new(gm_a, armory_class).resolve

      expect { scope.find(armory.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "criterion 3: given his own universe, when game master A changes the new attributes" do
    it "allows the update and stores the new values" do
      armory = create_weapon(universe_a)
      armory.assign_attributes(new_values)

      expect(policy_class.new(gm_a, armory).update?).to be(true)
      expect(armory.save).to be(true)
      expect(stored_weapon_attributes(armory)).to eq(new_values.transform_keys(&:to_s))
    end
  end
end
