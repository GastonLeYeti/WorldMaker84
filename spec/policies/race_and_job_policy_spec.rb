require "rails_helper"

# Acceptance (Trello ZIasTWZS "Modèles Race et Métier"), criteria 1 and 2 on
# the policy side, for both models. The contract is at the top of
# spec/factories/races_and_jobs.rb.
RSpec.describe "RacePolicy and JobPolicy", type: :model do
  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let(:universe_a) { create(:universe, owner: gm_a, name: "Cendres d'Alice") }
  let(:universe_b) { create(:universe, owner: gm_b, name: "Brumes de Bastien") }
  let(:official) { create(:universe, :official, name: "Valmorne officiel") }

  { "Race" => :race, "Job" => :job }.each do |class_name, factory|
    describe "#{class_name}Policy" do
      let(:model) { class_name.constantize }
      let(:policy_class) { "#{class_name}Policy".constantize }
      let!(:record_a) { create(factory, universe: universe_a, name: "Secret de A") }
      let!(:record_b) { create(factory, universe: universe_b, name: "Secret de B") }
      let!(:official_record) { create(factory, universe: official, name: "Humain officiel") }

      def rights(policy_class, user, record)
        %i[show? create? update? destroy?].index_with { |right| policy_class.new(user, record).public_send(right) }
      end

      def scope_for(policy_class, model, user) = policy_class::Scope.new(user, model).resolve

      it "is the policy Pundit resolves for a #{class_name}" do
        expect(Pundit.policy!(gm_a, record_a)).to be_a(policy_class)
      end

      describe "criterion 1: given a #{class_name.downcase} of a universe of game master A, when game master " \
               "B or a visitor loads it or tries to change it, then it is absent from his scope and nothing " \
               "is changed" do
        it "denies every right to game master B" do
          expect(rights(policy_class, gm_b, record_a)).to eq(show?: false, create?: false, update?: false, destroy?: false)
        end

        it "denies every right to a visitor, without raising" do
          expect(rights(policy_class, nil, record_a)).to eq(show?: false, create?: false, update?: false, destroy?: false)
        end

        it "denies game master B a new #{class_name.downcase} built in the universe of A" do
          forged = model.new(universe: universe_a, name: "Forged", own_skill: "Forged.")

          expect(policy_class.new(gm_b, forged).create?).to be(false)
        end

        it "leaves the #{class_name.downcase} of A out of the scope of B and of a visitor" do
          expect(scope_for(policy_class, model, gm_b).to_a).not_to include(record_a)
          expect(scope_for(policy_class, model, nil).to_a).to eq([])
        end

        it "answers RecordNotFound for a forged id, the same as for an unknown id, without leaking the name" do
          unknown = model.maximum(:id) + 1000

          expect { scope_for(policy_class, model, gm_b).find(record_a.id) }
            .to raise_error(ActiveRecord::RecordNotFound) { |error| expect(error.message).not_to include("Secret") }
          expect { scope_for(policy_class, model, gm_b).find(unknown) }.to raise_error(ActiveRecord::RecordNotFound)
          expect { scope_for(policy_class, model, nil).find(record_a.id) }.to raise_error(ActiveRecord::RecordNotFound)
        end

        it "gives the owner A every right on his #{class_name.downcase}, and his scope holds it" do
          expect(rights(policy_class, gm_a, record_a)).to eq(show?: true, create?: true, update?: true, destroy?: true)
          expect(scope_for(policy_class, model, gm_a).to_a).to include(record_a)
          expect(scope_for(policy_class, model, gm_a).to_a).not_to include(record_b)
        end
      end

      describe "criterion 2: given a #{class_name.downcase} of an official universe, when a game master " \
               "tries to create, update or destroy it in that universe, then it is refused and the official " \
               "universe stays unchanged" do
        it "lets any signed-in game master read it, never write it" do
          [ gm_a, gm_b ].each do |account|
            expect(rights(policy_class, account, official_record))
              .to eq(show?: true, create?: false, update?: false, destroy?: false)
          end
        end

        it "refuses the creation of a new #{class_name.downcase} in the official universe" do
          forged = model.new(universe: official, name: "Forged", own_skill: "Forged.")

          expect(policy_class.new(gm_a, forged).create?).to be(false)
          expect { Pundit.authorize(gm_a, forged, :create?) }.to raise_error(Pundit::NotAuthorizedError)
        end

        it "lists it in the scope of every signed-in account" do
          expect(scope_for(policy_class, model, gm_a).to_a).to include(official_record)
          expect(scope_for(policy_class, model, gm_b).to_a).to include(official_record)
        end

        it "leaves the official universe and its content unchanged after the refusals" do
          before = model.where(universe: official).order(:id).map(&:attributes)
          universe_before = Universe.find(official.id).attributes

          %i[create? update? destroy?].each do |right|
            expect { Pundit.authorize(gm_a, official_record, right) }.to raise_error(Pundit::NotAuthorizedError)
          end

          expect(model.where(universe: official).order(:id).map(&:attributes)).to eq(before)
          expect(Universe.find(official.id).attributes).to eq(universe_before)
        end
      end
    end
  end
end
