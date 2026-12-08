require "rails_helper"

# Acceptance (ticket "Party rattachée à un Universe : colonne universe_id,
# association et cloisonnement de lecture").
#
# Contract asked of the developer:
# - `parties.universe_id` references `universes` (foreign key, ON DELETE
#   RESTRICT); `Party belongs_to :universe`, `Universe has_many :parties`;
# - the `:party` factory provides a persisted universe (spec/factories/parties.rb
#   is to be updated by the developer: this file does not touch it);
# - the universe of a party is read through PartyPolicy::Scope only (members).
# Not automatable here: the choice for existing rows (nullable column with
# presence validation on create, or other) is justified in the PR.
RSpec.describe "Party attached to a Universe", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:universe) { Universe.create!(name: "Secret Realm Zeta", owner: create_account(10)) }
  let(:party) { Party.create!(name: "Table U", universe: universe) }
  let(:other_party) { Party.create!(name: "Table V", universe: Universe.create!(name: "Other Realm", owner: create_account(11))) }
  let(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:other_table_player) { create_account(3).tap { |account| join(other_party, account, player_role) } }
  let(:stranger) { create_account(4) }

  def scope_for(user) = PartyPolicy::Scope.new(user, Party).resolve

  def insert_party_sql(universe_id)
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      INSERT INTO parties (name, universe_id, created_at, updated_at)
      VALUES ('Forged', #{connection.quote(universe_id)}, NOW(), NOW())
    SQL
  end

  describe "reading the universe of a party (forged identifiers included)" do
    before { [ party, game_master, player, other_table_player, stranger ] }

    it "gives an anonymous visitor no party, hence no universe" do
      expect(scope_for(nil).where(universe_id: universe.id)).to be_empty
      expect { scope_for(nil).find(party.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "gives a stranger no party of this universe, even by forging the identifiers" do
      expect(scope_for(stranger).where(universe_id: universe.id)).to be_empty
      expect { scope_for(stranger).find(party.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "gives a player of another table no party of this universe" do
      expect(scope_for(other_table_player).where(universe_id: universe.id)).to be_empty
      expect { scope_for(other_table_player).find(party.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "gives the members of the table the party, hence its universe" do
      expect(scope_for(game_master).find(party.id).universe).to eq(universe)
      expect(scope_for(player).find(party.id).universe).to eq(universe)
    end

    { "a stranger" => :stranger, "a player of another table" => :other_table_player }.each do |label, account|
      it "does not reveal the universe of the party on its tab to #{label}" do
        sign_in_via_form(email: public_send(account).email)
        get "/parties/#{party.id}/partie"
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(universe.name)
      end
    end

    it "does not reveal the universe of the party to an anonymous visitor" do
      get "/parties/#{party.id}/partie"
      expect(response).not_to have_http_status(:ok)
      expect(response.body).not_to include(universe.name)
    end
  end

  describe "a party with an unknown universe" do
    let(:unknown_id) { (Universe.maximum(:id) || 0) + 1_000 }

    it "is refused by the validation" do
      record = Party.new(name: "Ghost", universe_id: unknown_id)
      expect(record).not_to be_valid
      expect { Party.create!(name: "Ghost", universe_id: unknown_id) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "is refused by the foreign key on a direct insertion" do
      expect { insert_party_sql(unknown_id) }.to raise_error(ActiveRecord::InvalidForeignKey)
    end

    it "has a foreign key from parties.universe_id to universes that restricts deletion" do
      foreign_key = ActiveRecord::Base.connection.foreign_keys("parties").find { |fk| fk.column == "universe_id" }
      expect(foreign_key).not_to be_nil
      expect(foreign_key.to_table).to eq("universes")
      expect(foreign_key.on_delete).to eq(:restrict)
    end
  end

  describe "deleting a universe used by a party" do
    before { party }

    it "is refused by the model and the party keeps its universe" do
      expect(universe.destroy).to be(false)
      expect(Universe.exists?(universe.id)).to be(true)
      expect(party.reload.universe).to eq(universe)
    end

    it "is refused by the database when the model is bypassed" do
      # Savepoint: the refused DELETE would otherwise abort the surrounding PostgreSQL transaction.
      expect do
        ActiveRecord::Base.transaction(requires_new: true) { Universe.where(id: universe.id).delete_all }
      end.to raise_error(ActiveRecord::InvalidForeignKey)
      expect(party.reload.universe_id).to eq(universe.id)
    end

    it "lists the party on the universe" do
      expect(universe.parties).to contain_exactly(party)
    end
  end

  describe "the association and the factory" do
    it "makes party.universe return the attached universe to a member who reloads it" do
      member = create_account(5).tap { |account| join(party, account, player_role) }
      expect(scope_for(member).find(party.id).universe).to eq(universe)
    end

    it "produces a valid party with a persisted universe from the :party factory" do
      built = FactoryBot.create(:party)
      expect(built).to be_persisted
      expect(built.universe).to be_a(Universe)
      expect(built.universe).to be_persisted
      expect(built.reload.universe_id).to eq(built.universe.id)
    end
  end
end
