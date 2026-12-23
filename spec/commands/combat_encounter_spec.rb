require "rails_helper"

# Rules of the combat that the request specs do not reach: removal of the
# current participant or of a fighting creature, pawns and creature instances
# sharing the cells, deletion of a party that fought.
RSpec.describe CombatEncounter, :combat do
  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  before { fix_initiative_die }

  # Order with every d20 at 10: wolf, Alia, Brom.
  def start = described_class.start(party, [ scene[:alia], scene[:brom], scene[:wolf_token] ])

  it "passes the turn on, resetting the successor, when the current participant is removed" do
    combat = start
    alia = combat.participants.find_by(character: scene[:alia])
    alia.update!(action_used: true, movement_used: 4)

    described_class.new(combat).remove(combat.current_participant)

    expect(combat.reload.current_participant).to eq(alia)
    expect(alia.reload.slice(:action_used, :movement_used)).to eq("action_used" => false, "movement_used" => 0)
    expect(combat.round).to eq(1)
  end

  it "keeps the combat open without current participant once the last one leaves, then the next one added plays" do
    combat = described_class.start(party, [ scene[:alia] ])
    described_class.new(combat).remove(combat.participants.first)

    expect(combat.reload).to have_attributes(current_participant_id: nil, ended_at: nil)
    expect { described_class.new(combat).next_turn }.not_to raise_error

    described_class.new(combat).add(scene[:brom])
    expect(combat.reload.current_participant.character).to eq(scene[:brom])
  end

  it "refuses any command once the combat is over" do
    combat = start
    described_class.new(combat).finish

    expect { described_class.new(combat).next_turn }.to raise_error(described_class::Refused)
  end

  it "takes a removed creature instance out of the active combat, the turn passing on" do
    combat = start
    expect(combat.current_participant.creature_token).to eq(scene[:wolf_token])

    CreatureTokenRemoval.call(scene[:wolf_token])

    expect(CreatureToken.exists?(scene[:wolf_token].id)).to be(false)
    expect(combat.reload.participants.map(&:name)).to eq(%w[Alia Brom])
    expect(combat.current_participant.name).to eq("Alia")
  end

  it "removes an instance that fought in an ended combat" do
    combat = start
    described_class.new(combat).finish

    expect { CreatureTokenRemoval.call(scene[:wolf_token]) }.to change(CombatParticipant, :count).by(-1)
  end

  describe "pawns and creature instances share the cells" do
    it "refuses a pawn on the cell of a creature instance" do
      pawn = scene[:alia].token_position

      expect(pawn.update(x: CombatHelpers::WOLF_CELL[0], y: CombatHelpers::WOLF_CELL[1])).to be(false)
      expect(pawn.errors[:base]).to include(I18n.t("activerecord.errors.models.token_position.attributes.base.occupied_by_creature"))
    end

    it "places the pawn of a new sheet beside a creature standing on the start point" do
      map = scene[:map]
      map.update!(start_points: [ CombatHelpers::WOLF_CELL ])
      newcomer = create(:character, party: party.reload, user: player_of(party))

      expect(newcomer.token_position).to be_present
      expect([ newcomer.token_position.x, newcomer.token_position.y ]).not_to eq(CombatHelpers::WOLF_CELL)
    end
  end

  it "deletes the combat and the creature instances with the records of the party" do
    start

    expect { Party.transaction { PartyOwnedRecords.delete_for(party) } }
      .to change { [ Combat.count, CombatParticipant.count, CreatureToken.count ] }.to([ 0, 0, 0 ])
  end
end
