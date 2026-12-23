require "rails_helper"

# Before the publication of the map the players and the screen see no cell:
# no creature of the combat is ever named to them, and none can be placed.
# A player whose character leaves the combat keeps no stale `me`, and a
# creature moved by the game master updates the order of the table at once.
RSpec.describe "Combat and map publication", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  def personal_stream_of(user) = PlayerCombatChannel.stream_name(party.id, user.id)

  def active_combat = Combat.active_for(party)

  before do
    fix_initiative_die
    go_online(party, scene[:alia_user])
    sign_in_through_form(scene[:gm])
  end

  describe "on an unpublished map" do
    before { scene[:map].update_columns(published_at: nil) }

    it "never names a creature to a player reading the combat" do
      start_combat(party, characters: [ scene[:alia] ], creature_tokens: [ scene[:wolf_token] ])
      sign_in_through_form(scene[:alia_user])
      body = send_json(:get, combat_path(party)).body

      expect(response).to have_http_status(:ok)
      expect(names_in_order(response.parsed_body["combat"])).to eq([ "Alia" ])
      expect(body).not_to include("Loup des brumes")
    end

    it "never names a creature to the screen, initial state and broadcast alike" do
      clear_broadcasts
      start_combat(party, characters: [ scene[:alia] ], creature_tokens: [ scene[:wolf_token] ])

      initiative = wire(TvProjection.initial_state(party)[:initiative])
      expect(initiative["participants"].map { |entry| entry["name"] }).to eq([ "Alia" ])
      expect(JSON.generate(stream_messages(screen_stream_of(party)))).not_to include("Loup des brumes")
      expect(JSON.generate(stream_messages(table_stream_of(party)))).not_to include("Loup des brumes")
      expect(JSON.generate(stream_messages(personal_stream_of(scene[:alia_user])))).not_to include("Loup des brumes")
    end

    it "refuses to place a creature (422) and creates nothing" do
      expect do
        send_json(:post, creature_tokens_path(party), { creature_id: scene[:wolf].id, x: 4, y: 5 })
      end.not_to change(CreatureToken, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to be_present
    end
  end

  it "sends the order without `me` to a player whose character left the combat" do
    gm_combat = start_combat(party, characters: [ scene[:alia], scene[:brom] ], creature_tokens: [ scene[:wolf_token] ])
    clear_broadcasts
    send_json(:delete, participants_path(party, participant_named(gm_combat, "Brom")["id"]))

    expect(response).to have_http_status(:success)
    last = events(personal_stream_of(scene[:brom_user]), "combat_updated").last
    expect(last["combat"]).not_to have_key("me")
    expect(names_in_order(last["combat"])).not_to include("Brom")
  end

  it "sends the table the new order when the game master moves a fighting creature out of sight" do
    start_combat(party, characters: [ scene[:alia] ], creature_tokens: [ scene[:wolf_token] ])
    clear_broadcasts
    send_json(:patch, creature_tokens_path(party, scene[:wolf_token].id), { x: CombatHelpers::GHOUL_CELL[0], y: CombatHelpers::GHOUL_CELL[1] + 1 })

    expect(response).to have_http_status(:ok)
    last = events(table_stream_of(party), "combat_updated").last
    expect(names_in_order(last["combat"])).to eq([ "Alia" ])
  end
end
