require "rails_helper"

# Personal combat stream of a player: his own hit points, state, actions and
# movement reach him live (damage, healing, actions checked by the game
# master, new turn) and nobody else; the shared streams stay unchanged.
RSpec.describe "Personal combat stream of a player", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  def personal_stream_of(user) = PlayerCombatChannel.stream_name(party.id, user.id)

  def last_combat_for(user) = events(personal_stream_of(user), "combat_updated").last&.dig("combat")

  before do
    fix_initiative_die
    sign_in_through_form(scene[:gm])
    start_combat(party, characters: [ scene[:alia], scene[:brom] ], creature_tokens: [ scene[:wolf_token] ])
  end

  it "sends the damage of a character to its owner only, with his own state" do
    clear_broadcasts
    send_json(:patch, character_hit_points_path(party, scene[:brom]), { change: "damage", amount: 8 })

    me = last_combat_for(scene[:brom_user])["me"]
    expect(me.dig("hit_points", "current")).to eq(scene[:brom].reload.current_hit_points)
    expect(me["participant_id"]).to eq(participant_named(read_combat(party), "Brom")["id"])
    expect(last_combat_for(scene[:alia_user])["me"]["hit_points"]["current"]).to eq(scene[:alia].max_hit_points)
  end

  it "never sends one player the values of another" do
    clear_broadcasts
    send_json(:patch, character_hit_points_path(party, scene[:brom]), { change: "damage", amount: 8 })

    alia_messages = stream_messages(personal_stream_of(scene[:alia_user]))
    brom_id = participant_named(read_combat(party), "Brom")["id"]
    expect(alia_messages.map { |message| message.dig("combat", "me", "participant_id") }.uniq)
      .to eq([ participant_named(read_combat(party), "Alia")["id"] ])
    expect(alia_messages.flat_map { |message| message.dig("combat", "participants") }.map(&:keys).flatten.uniq)
      .to contain_exactly("id", "name", "kind", "current")
    expect(alia_messages.map { |message| message.dig("combat", "me", "participant_id") }).not_to include(brom_id)
  end

  it "sends the actions checked by the game master to the owner" do
    clear_broadcasts
    id = participant_named(read_combat(party), "Alia")["id"]
    send_json(:patch, participants_path(party, id), { action_used: true })

    expect(last_combat_for(scene[:alia_user]).dig("me", "actions", "action")).to be(true)
  end

  it "sends the new turn to every player fighting" do
    clear_broadcasts
    send_json(:post, combat_path(party, "/next_turn"))

    expect(last_combat_for(scene[:alia_user])["round"]).to eq(1)
    expect(last_combat_for(scene[:brom_user])["participants"].count { |entry| entry["current"] }).to eq(1)
  end

  it "sends nothing on the personal streams once the combat is over" do
    clear_broadcasts
    send_json(:delete, combat_path(party))

    expect(stream_messages(personal_stream_of(scene[:alia_user]))).to be_empty
    expect(events(table_stream_of(party), "combat_updated").last["combat"]).to be_nil
  end
end
