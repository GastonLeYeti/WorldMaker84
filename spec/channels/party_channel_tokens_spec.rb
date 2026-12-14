require "rails_helper"
require "json"

# Acceptance (Trello lIJwq10p "Pions dans l'état initial du canal de la
# partie : projections MJ et table (id, case, pseudo, « mon pion »), aucun
# pion tant que la carte n'est pas publiée"), label revised by Trello GRKN6QQO
# "Nom de personnage": the label is the character name, never the pseudo.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones). It
# extends the contract of spec/support/party_channel_helpers.rb:
# - when the map is served to the subscriber (game master: the party has a
#   map, published or not; player: the map is published), the initial state
#   is `{ "event" => "initial_state", "map" => map, "tokens" => tokens }`;
#   `tokens` is an Array (possibly empty) of the pawns of the map of the
#   party, in any order;
# - when the map is not served (no map, or a player and an unpublished map),
#   the initial state stays exactly `{ "event" => "initial_state", "map" => nil }`:
#   no `tokens` key at all, not even an empty list;
# - a pawn of the game master view (GmProjection) has exactly the keys `id`
#   (the TokenPosition id), `x`, `y` and `label`;
# - a pawn of the player view (TableProjection) has exactly the keys `id`,
#   `x`, `y`, `label` and `mine` (true for the pawn of the sheet of the
#   subscriber, false otherwise);
# - `label` is the name of the character of the sheet (Trello GRKN6QQO),
#   never the pseudo of its account. The player view only holds the pawns
#   in sight (fog of war, spec/support/fog_of_war_helpers.rb): the two pawns
#   of the table stand close enough to see each other.
# Keys may be strings or symbols.
RSpec.describe "Party channel: pawns in the initial state", :party_channel, type: :channel do
  GM_TOKEN_KEYS = %w[id x y label].freeze
  TABLE_TOKEN_KEYS = %w[id x y label mine].freeze
  TOKEN_KEY_NAMES = %w[tokens token_positions pawns].freeze

  let!(:table) { table_of_three }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:player_a) { table[2].tap { |user| user.update!(pseudo: "Aldric") } }
  let!(:player_b) { create(:party_membership, :player, party: party, user: create(:user, pseudo: "Brune")).user }
  let(:published) { true }
  let!(:map) { detailed_map_for(party, published: published) }
  let!(:pawn_a) { pawn_for(party, map, player_a, id: 900_001, x: 0, y: 1, name: "Ysolde") }
  let!(:pawn_b) { pawn_for(party, map, player_b, id: 900_002, x: 2, y: 2, name: "Morwen") }

  # Party Y with its own map and pawn: never part of the state of the party.
  let!(:other_table) { table_of_three }
  let(:other_party) { other_table[0] }
  let(:other_gm) { other_table[1] }
  let(:other_player) { other_table[2] }
  let!(:other_map) { detailed_map_for(other_party) }
  let!(:other_pawn) { pawn_for(other_party, other_map, other_player, id: 900_003, x: 3, y: 2) }

  before { self.class.tests PartyChannel }

  # A sheet of +user+ in +party+ whose pawn stands on [x, y] with a fixed id,
  # far from the sequences of the other tables.
  def pawn_for(party, map, user, id:, x:, y:, name: nil)
    character = create(:character, party: party, user: user)
    character.update!(name: name) if name
    create(:token_position, id: id, map_state: map, character: character, x: x, y: y)
  end

  # The initial state as it goes over the wire (JSON round trip).
  def serialized_initial_state
    expect(initial_states.size).to eq(1)
    JSON.parse(JSON.generate(initial_states.first))
  end

  def received_tokens = serialized_initial_state.fetch("tokens")

  def token_by_id(id) = received_tokens.find { |token| token["id"] == id }

  def pseudo_of(user) = PublicAccountProjection.call(user)[:pseudo]

  def name_of(pawn) = Character.find(pawn.character_id).name

  # Keys naming a list of pawns, at any depth of the received messages.
  def token_keys_received
    keys = received_messages.flat_map { |message| collect_keys(message) }
    keys & TOKEN_KEY_NAMES
  end

  def collect_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| collect_keys(item) }
    when Array then value.flat_map { |item| collect_keys(item) }
    else []
    end
  end

  describe "criterion 1: given an unpublished map and a player of the table, when he subscribes to the " \
           "party channel, then his initial state contains no pawn key (nor empty list) and no map data" do
    let(:published) { false }

    before { subscribe_as(player_a, party.id) }

    it "confirms the subscription with an initial state reduced to the event and a nil map" do
      expect(subscription).to be_confirmed
      expect(serialized_initial_state.except("presence")).to eq("event" => "initial_state", "map" => nil)
    end

    it "carries no pawn key at any depth, although the table has pawns" do
      expect(TokenPosition.where(map_state: map).count).to eq(2)
      expect(token_keys_received).to be_empty
    end

    it "reveals neither a position, a pseudo of another member nor a cell kind" do
      # The presence of the table lists the pseudos of the members by design.
      payload = JSON.generate(received_messages.map { |message| message.to_h.stringify_keys.except("presence") })

      expect(payload).not_to include(player_b.pseudo)
      expect(payload).not_to match(/wall|city|building|terrain|"x"|"y"/)
    end
  end

  describe "criterion 2: given a pawn served to any role, when the serialized initial state is inspected, " \
           "then each pawn carries exactly the allowed keys and no e-mail, account id nor sheet data" do
    it "gives each pawn of the game master view (GmProjection) exactly id, x, y and label" do
      subscribe_as(gm, party.id)

      expect(received_tokens).not_to be_empty
      received_tokens.each { |token| expect(token.keys).to match_array(GM_TOKEN_KEYS) }
    end

    it "gives each pawn of the player view (TableProjection) exactly id, x, y, label and mine" do
      subscribe_as(player_a, party.id)

      expect(received_tokens).not_to be_empty
      received_tokens.each { |token| expect(token.keys).to match_array(TABLE_TOKEN_KEYS) }
    end

    it "identifies a pawn by its TokenPosition id, never by the sheet or the account" do
      subscribe_as(player_a, party.id)

      expect(received_tokens.map { |token| token["id"] }).to contain_exactly(pawn_a.id, pawn_b.id)
    end

    { "game master" => :gm, "player" => :player_a }.each do |role, member|
      it "exposes no e-mail address nor sheet data to the #{role}" do
        subscribe_as(public_send(member), party.id)
        payload = JSON.generate(received_messages)

        tokens = JSON.generate(received_tokens)

        [ gm, player_a, player_b ].each { |user| expect(payload).not_to include(user.email) }
        expect(payload).not_to match(/"(email|user_id|character_id|race|race_id|job|job_id|readable_id)"/)
        expect(tokens).not_to match(/_points|strength|dexterity|constitution|intelligence|wisdom|charisma|skill/)
      end
    end
  end

  describe "criterion 3: given an account foreign to the table, or anonymous, when it subscribes to the " \
           "channel of this party, then the subscription is rejected and no pawn is sent" do
    {
      "an anonymous connection" => -> { nil },
      "a signed-in account with no membership" => -> { create(:user) },
      "the player of another table forging the id of the party" => -> { other_player },
      "the game master of another table forging the id of the party" => -> { other_gm }
    }.each do |label, who|
      it "rejects #{label} and transmits nothing" do
        subscribe_as(instance_exec(&who), party.id)

        expect(subscription).to be_rejected
        expect(subscription.streams).to be_empty
        expect(transmissions).to be_empty
      end
    end

    it "never sends the pawns of another table to a member who subscribes to his own party" do
      subscribe_as(gm, party.id)

      expect(received_tokens.map { |token| token["id"] }).not_to include(other_pawn.id)
      expect(JSON.generate(received_messages)).not_to include(other_player.pseudo)
    end
  end

  describe "criterion 4: given a published map with two pawns (one for player A, one for player B), when " \
           "player A subscribes, then he receives both pawns with their cells and the name of their character " \
           "as label, and mine is true for his own only" do
    before { subscribe_as(player_a, party.id) }

    it "sends the two pawns of the table, and only them" do
      expect(received_tokens.size).to eq(2)
    end

    it "gives each pawn its cell and the name of its character as label, never the pseudo of its owner" do
      expect(token_by_id(pawn_a.id)).to include("x" => 0, "y" => 1, "label" => name_of(pawn_a))
      expect(token_by_id(pawn_b.id)).to include("x" => 2, "y" => 2, "label" => name_of(pawn_b))
      expect(received_tokens.map { |token| token["label"] }).to contain_exactly("Ysolde", "Morwen")
      expect(JSON.generate(received_tokens)).not_to include(pseudo_of(player_a), pseudo_of(player_b))
    end

    it "marks his own pawn as mine (true) and the pawn of player B as not mine (false)" do
      expect(token_by_id(pawn_a.id)["mine"]).to be(true)
      expect(token_by_id(pawn_b.id)["mine"]).to be(false)
    end

    it "keeps the map of the player view next to the pawns" do
      expect(serialized_initial_state.keys).to contain_exactly("event", "map", "presence", "tokens")
      expect(serialized_initial_state["map"]).to eq(JSON.parse(JSON.generate(TableProjection.map_state(map.reload))))
    end
  end

  describe "player B of the same published table" do
    it "sees mine true on his pawn only" do
      subscribe_as(player_b, party.id)

      expect(token_by_id(pawn_b.id)["mine"]).to be(true)
      expect(token_by_id(pawn_a.id)["mine"]).to be(false)
    end
  end

  describe "criterion 5: given the game master of the table, map published or not, when he subscribes, " \
           "then he receives every pawn of the table with x, y and label, without any mine flag" do
    [ true, false ].each do |state|
      context(state ? "with a published map" : "with an unpublished map") do
        let(:published) { state }

        before { subscribe_as(gm, party.id) }

        it "receives every pawn of the table with its cell and label" do
          expect(received_tokens).to contain_exactly(
            { "id" => pawn_a.id, "x" => 0, "y" => 1, "label" => name_of(pawn_a) },
            { "id" => pawn_b.id, "x" => 2, "y" => 2, "label" => name_of(pawn_b) }
          )
        end

        it "never carries a mine flag" do
          expect(JSON.generate(received_messages)).not_to include("\"mine\"")
        end

        it "keeps the game master view of the map next to the pawns" do
          # fog_memory and vision: the settings of the fog of the game master
          # (spec/support/fog_gm_controls_helpers.rb).
          expect(serialized_initial_state.keys).to contain_exactly("event", "map", "presence", "tokens", "fog_memory", "vision")
          expect(serialized_initial_state["map"]).to eq(JSON.parse(JSON.generate(GmProjection.map_state(map.reload))))
        end
      end
    end

    it "receives an empty list when the map has no pawn yet" do
      TokenPosition.where(map_state: map).delete_all
      subscribe_as(gm, party.id)

      expect(received_tokens).to eq([])
    end
  end
end
