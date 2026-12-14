require "rails_helper"
require "json"

# Acceptance (Trello GRKN6QQO "Nom de personnage"), criterion 2: contract of
# the pawns of GmProjection.tokens and TableProjection.tokens. The label is
# the character name; neither the e-mail, the account id nor the pseudo of the
# owner is part of a pawn. Contract: spec/factories/characters.rb.
RSpec.describe "Pawn label projections", :party_channel do
  let!(:table) { table_of_three }
  let(:party) { table[0] }
  let(:player) { table[2].tap { |user| user.update!(pseudo: "Compte Aldric") } }
  let!(:tablemate) { create(:party_membership, :player, party: party, user: create(:user, pseudo: "Compte Brune")).user }
  let!(:map) { detailed_map_for(party, published: true) }
  let!(:pawn) { pawn_named(player, "Aldric le Rouge", x: 0, y: 1) }
  let!(:tablemate_pawn) { pawn_named(tablemate, "Brune Main-d'Acier", x: 2, y: 2) }

  def pawn_named(user, name, x:, y:)
    character = create(:character, party: party, user: user)
    character.update!(name: name)
    create(:token_position, map_state: map, character: character, x: x, y: y)
  end

  def serialized(tokens) = JSON.parse(JSON.generate(tokens))

  def expect_no_account_data(tokens)
    payload = JSON.generate(tokens)
    [ player, tablemate ].each do |user|
      expect(payload).not_to include(user.email)
      expect(payload).not_to include(user.pseudo)
    end
    expect(payload).not_to match(/"(email|user_id|character_id|pseudo|readable_id|name)"/)
  end

  describe "criterion 2: given the pawn projections served to the game master and to the table, when the " \
           "serialized initial state is inspected, then the label is the character name and neither the e-mail, " \
           "the account id nor the pseudo is part of the pawn" do
    describe "GmProjection.tokens" do
      let(:tokens) { serialized(GmProjection.tokens(map.reload)) }

      it "labels each pawn with the name of its character" do
        expect(tokens.to_h { |token| [ token["id"], token["label"] ] })
          .to eq(pawn.id => "Aldric le Rouge", tablemate_pawn.id => "Brune Main-d'Acier")
      end

      it "keeps exactly the keys id, x, y and label" do
        tokens.each { |token| expect(token.keys).to match_array(%w[id x y label]) }
      end

      it "carries neither the e-mail, the account id nor the pseudo of an owner" do
        expect_no_account_data(tokens)
      end
    end

    describe "TableProjection.tokens" do
      let(:tokens) { serialized(TableProjection.tokens(map.reload, player)) }

      # The player is online: both pawns stand in sight of his own (fog of war).
      before { PartyPresence.register(party_id: party.id, kind: "party", user_id: player.id) }

      it "labels each pawn with the name of its character, the own pawn included" do
        expect(tokens.to_h { |token| [ token["id"], [ token["label"], token["mine"] ] ] })
          .to eq(pawn.id => [ "Aldric le Rouge", true ], tablemate_pawn.id => [ "Brune Main-d'Acier", false ])
      end

      it "keeps exactly the keys id, x, y, label and mine" do
        tokens.each { |token| expect(token.keys).to match_array(%w[id x y label mine]) }
      end

      it "carries neither the e-mail, the account id nor the pseudo of an owner" do
        expect_no_account_data(tokens)
      end
    end
  end
end
