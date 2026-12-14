require "rails_helper"
require "json"

# Acceptance specs for Trello VFfj8NtG « Éditeur de carte (serveur) : le MJ
# modifie les cases (terrain, mur, ville, bâtiment, gomme) et le point de
# départ ». Contract at the top of spec/support/map_editor_helpers.rb. The maps
# and pawns are created by factory, never through the routes of other tickets.
RSpec.describe "Editing the map of a party (server side of the editor)", :map_editor, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { gm_of_party(party) }
  let!(:player) { player_of_party(party) }
  let!(:other_table_gm) { gm_of_party(other_party) }
  let!(:other_table_player) { player_of_party(other_party) }
  let!(:stranger) { create(:user) }

  # 20 x 20 map: a wall at (4, 4), terrain at (6, 6), one city at (10, 10),
  # start point at (2, 2). Unpublished unless +published+.
  def twenty_by_twenty(published: false, cities: [ [ 10, 10 ] ])
    marks = { [ 4, 4 ] => "wall", [ 6, 6 ] => "terrain" }
    cities.each { |cell| marks[cell] = "city" }
    traits = published ? [ :published ] : []
    create(:map_state, *traits, party: party, width: 20, height: 20,
                                cells: editor_grid(20, 20, marks), start_points: [ [ 2, 2 ] ])
  end

  let(:wall_batch) { { changes: [ { x: 1, y: 1, kind: "wall" } ] } }

  around { |example| with_forgery_protection { example.run } }

  describe "Étant donné un joueur de la table, un compte étranger et un visiteur anonyme / Quand chacun envoie " \
           "la requête de modification de cases sur la carte de la partie (requête forgée avec jeton CSRF valide) / " \
           "Alors le joueur et l'étranger reçoivent 404, l'anonyme est redirigé vers la connexion, et aucune " \
           "case de la carte n'a changé" do
    let!(:map) { twenty_by_twenty }
    let!(:before) { stored_map(map) }

    def expect_map_unchanged = expect(stored_map(map)).to eq(before)

    it "gives a player of the party a 404 and changes no cell" do
      sign_in_through_form(player)
      patch_map(party, wall_batch)

      expect(response).to have_http_status(:not_found)
      expect_map_unchanged
    end

    it "gives a stranger a 404 and changes no cell" do
      sign_in_through_form(stranger)
      patch_map(party, wall_batch)

      expect(response).to have_http_status(:not_found)
      expect_map_unchanged
    end

    it "redirects a visitor to the sign-in page and changes no cell" do
      patch_map_as_visitor(party, wall_batch)

      expect(response).to redirect_to("/users/sign_in")
      expect_map_unchanged
    end

    it "gives a player of another party a 404 and changes no cell" do
      sign_in_through_form(other_table_player)
      patch_map(party, wall_batch)

      expect(response).to have_http_status(:not_found)
      expect_map_unchanged
    end

    it "gives the game master of another party a 404 and changes no cell" do
      sign_in_through_form(other_table_gm)
      patch_map(party, wall_batch)

      expect(response).to have_http_status(:not_found)
      expect_map_unchanged
    end

    it "answers an unknown party like a foreign one (404)" do
      sign_in_through_form(other_table_gm)
      patch_map(Party.new(id: party.id + 1_000_000), wall_batch)

      expect(response).to have_http_status(:not_found)
    end

    it "edits only the map of the URL party, never the map of another party the game master plays in" do
      other_map = create(:map_state, party: other_party)
      other_before = stored_map(other_map)
      create(:party_membership, :player, party: other_party, user: game_master)
      sign_in_through_form(game_master)
      patch_map(other_party, wall_batch)

      expect(response).to have_http_status(:not_found)
      expect(stored_map(other_map)).to eq(other_before)
    end

    it "answers 404 to the game master of a party that has no map yet" do
      sign_in_through_form(other_table_gm)
      patch_map(other_party, wall_batch)

      expect(response).to have_http_status(:not_found)
      expect(MapState.where(party: other_party)).to be_empty
    end

    it "refuses the game master's request without a CSRF token and changes no cell" do
      sign_in_through_form(game_master)
      patch_map(party, wall_batch, token: :none)

      expect(response).not_to have_http_status(:success)
      expect_map_unchanged
    end

    it "refuses the game master's request with a forged CSRF token and changes no cell" do
      sign_in_through_form(game_master)
      patch_map(party, wall_batch, token: "forged-token")

      expect(response).not_to have_http_status(:success)
      expect_map_unchanged
    end

    it "broadcasts nothing when the request is refused" do
      sign_in_through_form(player)
      patch_map(party, wall_batch)

      expect(broadcasts(table_stream_of(party))).to be_empty
      expect(broadcasts(gm_stream_of(party))).to be_empty
    end

    it "lets the game master of the party pose a wall (2xx, cell written)" do
      sign_in_through_form(game_master)
      patch_map(party, wall_batch)

      expect(response).to have_http_status(:success)
      expect(MapState.find(map.id).cells[1][1]).to eq("wall")
    end
  end

  describe "Étant donné une carte qui contient déjà 2 villes / Quand le MJ envoie un lot qui pose un mur valide " \
           "et une troisième ville / Alors la réponse est 422 avec un message issu de `config/locales/fr.yml`, et ni " \
           "le mur ni la ville ne sont écrits (lot entier refusé)" do
    let!(:map) { twenty_by_twenty(cities: [ [ 10, 10 ], [ 12, 12 ] ]) }

    before { sign_in_through_form(game_master) }

    it "refuses the batch with a French message about the cities and writes neither the wall nor the city" do
      before = stored_map(map)
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" }, { x: 15, y: 15, kind: "city" } ])

      expect_refused_with(/ville/i)
      expect(stored_map(map)).to eq(before)
    end

    it "accepts the same wall alone (the refusal comes from the third city)" do
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" } ])

      expect(response).to have_http_status(:success)
      expect(MapState.find(map.id).cells[1][1]).to eq("wall")
    end

    it "accepts a batch that moves a city (erase one, pose another: still 2 cities)" do
      patch_map(party, changes: [ { x: 12, y: 12, kind: "empty" }, { x: 15, y: 15, kind: "city" } ])

      expect(response).to have_http_status(:success)
      cells = MapState.find(map.id).cells
      expect([ cells[12][12], cells[15][15], cells.flatten.count("city") ]).to eq([ "empty", "city", 2 ])
    end

    it "broadcasts nothing when the batch is refused" do
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" }, { x: 15, y: 15, kind: "city" } ])

      expect(broadcasts(table_stream_of(party))).to be_empty
      expect(broadcasts(gm_stream_of(party))).to be_empty
    end
  end

  describe "Étant donné une carte de 20 × 20 / Quand le MJ envoie une case en (25, 3), un type « lave » inconnu, " \
           "ou un point de départ posé sur un mur / Alors chacune de ces requêtes est refusée en 422 et la carte " \
           "reste identique" do
    let!(:map) { twenty_by_twenty }
    let!(:before) { stored_map(map) }

    before { sign_in_through_form(game_master) }

    it "refuses a cell at (25, 3) in 422 and keeps the map identical" do
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" }, { x: 25, y: 3, kind: "wall" } ])

      expect_refused_with(/grille/i)
      expect(stored_map(map)).to eq(before)
    end

    it "refuses negative coordinates in 422 and keeps the map identical" do
      patch_map(party, changes: [ { x: -1, y: 3, kind: "terrain" } ])

      expect_refused_with(/grille/i)
      expect(stored_map(map)).to eq(before)
    end

    it "refuses the unknown kind « lave » in 422 and keeps the map identical" do
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" }, { x: 3, y: 3, kind: "lave" } ])

      expect_refused_with(/inconnu/i)
      expect(stored_map(map)).to eq(before)
    end

    it "refuses a start point posed on a wall in 422 and keeps the map identical" do
      patch_map(party, start_point: [ 4, 4 ])

      expect_refused_with(/mur/i)
      expect(stored_map(map)).to eq(before)
    end

    it "refuses a start point posed on a cell the same batch turns into a wall" do
      patch_map(party, changes: [ { x: 8, y: 8, kind: "wall" } ], start_point: [ 8, 8 ])

      expect_refused_with(/mur/i)
      expect(stored_map(map)).to eq(before)
    end

    it "refuses a start point outside the grid in 422 and keeps the map identical" do
      patch_map(party, start_point: [ 20, 0 ])

      expect_refused_with(/grille/i)
      expect(stored_map(map)).to eq(before)
    end

    it "refuses a wall posed under the current start point in 422 and keeps the map identical" do
      patch_map(party, changes: [ { x: 2, y: 2, kind: "wall" } ])

      expect_refused_with(/mur/i)
      expect(stored_map(map)).to eq(before)
    end
  end

  describe "Étant donné une carte non publiée et un joueur abonné au canal de la partie / Quand le MJ pose un " \
           "mur, efface une case (retour à « vide ») et déplace le point de départ / Alors les trois changements " \
           "sont enregistrés et relus, et le joueur ne reçoit aucune diffusion" do
    let!(:map) { twenty_by_twenty }

    before { sign_in_through_form(game_master) }

    def edit_three_ways
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" }, { x: 6, y: 6, kind: "empty" } ],
                       start_point: [ 7, 3 ])
    end

    it "records the wall, the erased cell and the new start point" do
      edit_three_ways

      expect(response).to have_http_status(:success)
      stored = MapState.find(map.id)
      expect([ stored.cells[1][1], stored.cells[6][6], stored.start_points ]).to eq([ "wall", "empty", [ [ 7, 3 ] ] ])
    end

    it "leaves every other cell, the dimensions and the publication untouched" do
      expected = editor_grid(20, 20, { [ 4, 4 ] => "wall", [ 10, 10 ] => "city", [ 1, 1 ] => "wall" })
      edit_three_ways

      stored = MapState.find(map.id)
      expect([ stored.width, stored.height, stored.cells, stored.published_at ]).to eq([ 20, 20, expected, nil ])
    end

    it "records each change sent alone, in three requests" do
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" } ])
      patch_map(party, changes: [ { x: 6, y: 6, kind: "empty" } ])
      patch_map(party, start_point: [ 7, 3 ])

      stored = MapState.find(map.id)
      expect([ stored.cells[1][1], stored.cells[6][6], stored.start_points ]).to eq([ "wall", "empty", [ [ 7, 3 ] ] ])
    end

    it "poses every kind of the palette (terrain, wall, city, building, eraser)" do
      patch_map(party, changes: %w[terrain wall city building empty].each_with_index.map { |k, i| { x: i, y: 0, kind: k } })

      expect(response).to have_http_status(:success)
      expect(MapState.find(map.id).cells[0].first(5)).to eq(%w[terrain wall city building empty])
    end

    it "broadcasts nothing on the table stream the player listens to" do
      edit_three_ways

      expect(broadcasts(table_stream_of(party))).to be_empty
    end

    it "broadcasts the updated map to the game master only (GmProjection)" do
      edit_three_ways

      messages = editor_messages(gm_stream_of(party))
      expect(messages.size).to eq(1)
      expect(messages.first.fetch("map")).to eq(json_of(GmProjection.map_state(MapState.find(map.id))))
    end
  end

  describe "Étant donné une carte publiée et un joueur abonné / Quand le MJ pose un mur / Alors le joueur reçoit " \
           "sur le canal de la partie l'état mis à jour, filtré par la projection joueur (aucune information " \
           "réservée au MJ) ; et Étant donné une partie fermée, la même requête du MJ est refusée en 403 sans " \
           "modification" do
    let!(:map) { twenty_by_twenty(published: true) }

    # The player is online with a pawn in sight of the edited cell, so that
    # the fog of war shows it to the table; the setup broadcasts are forgotten.
    before do
      character = create(:character, party: party, user: player)
      create(:token_position, map_state: map, character: character, x: 2, y: 2)
      PartyPresence.register(party_id: party.id, kind: "party", user_id: player.id)
      ActionCable.server.pubsub.clear
    end

    before { sign_in_through_form(game_master) }

    it "broadcasts exactly one map_updated message on the table stream" do
      patch_map(party, wall_batch)

      expect(editor_messages(table_stream_of(party)).size).to eq(1)
    end

    it "carries the updated player view of the map (TableProjection) on the table stream" do
      patch_map(party, wall_batch)

      message = editor_messages(table_stream_of(party)).first
      expect(message).not_to be_nil, "no map_updated message on the table stream"
      expect(message.fetch("map")).to eq(json_of(TableProjection.map_state(MapState.find(map.id))))
      expect(message.dig("map", "cells", 1, 1)).to eq("wall")
    end

    it "never carries the start point, an e-mail or a model internal on the table stream" do
      patch_map(party, changes: [ { x: 1, y: 1, kind: "wall" } ], start_point: [ 7, 3 ])

      payloads = broadcasts(table_stream_of(party))
      expect(payloads).not_to be_empty
      expect(payloads.flat_map { |raw| deep_keys(JSON.parse(raw)) })
        .not_to include("start_points", "start_point", "email", "party_id", "created_at", "updated_at", "published_at")
      [ game_master, player ].each { |user| expect(payloads.join).not_to include(user.email) }
    end

    it "broadcasts nothing on the streams of another party" do
      patch_map(party, wall_batch)

      expect(broadcasts(table_stream_of(other_party))).to be_empty
      expect(broadcasts(gm_stream_of(other_party))).to be_empty
    end

    it "refuses the same request of the game master on a closed party in 403 without any change" do
      party.update_columns(closed_at: Time.utc(2026, 11, 20, 10, 0, 0))
      before = stored_map(map)
      patch_map(party, wall_batch)

      expect(response).to have_http_status(:forbidden)
      expect(stored_map(map)).to eq(before)
      expect(broadcasts(table_stream_of(party))).to be_empty
    end
  end

  describe "Étant donné une carte de la partie dont on demande une largeur ou une hauteur supérieure à 100 " \
           "cases ou inférieure à 1 (requête forgée comprise) / Quand le MJ envoie cette modification / Alors elle " \
           "est refusée côté serveur par une erreur de validation en clair, et la carte reste identique" do
    let!(:map) { twenty_by_twenty }
    let!(:before) { stored_map(map) }

    before { sign_in_through_form(game_master) }

    { width: [ 101, 0, -3 ], height: [ 101, 0, -3 ] }.each do |dimension, values|
      label = dimension == :width ? /largeur/i : /hauteur/i
      values.each do |value|
        it "refuses a #{dimension} of #{value} with a validation error in plain French and keeps the map identical" do
          patch_map(party, wall_batch.merge(dimension => value))

          expect_refused_with(label)
          expect(stored_map(map)).to eq(before)
        end
      end
    end

    it "refuses a non-integer width with a validation error and keeps the map identical" do
      patch_map(party, wall_batch.merge(width: "huge"))

      expect_refused_with(/largeur/i)
      expect(stored_map(map)).to eq(before)
    end
  end

  describe "Étant donné une carte avec une fiche de la partie sans pion et un point de départ que le MJ pose sur " \
           "une case dont aucune case praticable libre ne permet de placer cette fiche (point de départ occupé, plus " \
           "aucune case libre) / Quand le MJ envoie la pose du point de départ / Alors la demande est refusée par une " \
           "erreur de validation en clair (config/locales/fr.yml) demandant au MJ de libérer de la place, le point de " \
           "départ n'est pas modifié et aucun pion n'est créé (vérifié en base)" do
    # 3 x 2 map with two practicable cells only, (0, 0) and (1, 0), both taken
    # by a pawn; a third sheet has no pawn. The sheets are created while the
    # map has no start point, so none is placed on creation.
    let!(:map) do
      create(:map_state, party: party, width: 3, height: 2, start_points: [],
                         cells: editor_grid(3, 2, { [ 2, 0 ] => "wall", [ 0, 1 ] => "wall", [ 1, 1 ] => "wall", [ 2, 1 ] => "wall" }))
    end
    let!(:sheets) { Array.new(3) { create(:character, party: party, user: player_of_party(party)) } }

    before do
      create(:token_position, map_state: map, character: sheets[0], x: 0, y: 0)
      create(:token_position, map_state: map, character: sheets[1], x: 1, y: 0)
      sign_in_through_form(game_master)
    end

    def expect_free_room_error
      message = I18n.t("parties.map.errors.no_free_cell", default: nil)
      expect(message).to be_a(String).and(match(/place/i)), "missing French message parties.map.errors.no_free_cell"
      expect_refused_with(Regexp.new(Regexp.escape(message)))
    end

    it "refuses the start point on an occupied cell with the free-room message, start point unchanged, no pawn created" do
      pawns_before = pawn_snapshot
      patch_map(party, start_point: [ 0, 0 ])

      expect_free_room_error
      expect(MapState.find(map.id).start_points).to eq([])
      expect(pawn_snapshot).to eq(pawns_before)
      expect(TokenPosition.where(character: sheets[2])).not_to exist
    end

    it "keeps the previous start point when it is moved onto a map without free room" do
      map.update_columns(start_points: [ [ 1, 0 ] ])
      pawns_before = pawn_snapshot
      patch_map(party, start_point: [ 0, 0 ])

      expect_free_room_error
      expect(MapState.find(map.id).start_points).to eq([ [ 1, 0 ] ])
      expect(pawn_snapshot).to eq(pawns_before)
    end

    it "writes none of the cells of the same batch when the start point is refused" do
      before = stored_map(map)
      patch_map(party, changes: [ { x: 1, y: 0, kind: "terrain" } ], start_point: [ 0, 0 ])

      expect_free_room_error
      expect(stored_map(map)).to eq(before)
    end

    it "broadcasts nothing when the start point is refused" do
      patch_map(party, start_point: [ 0, 0 ])

      expect(broadcasts(table_stream_of(party))).to be_empty
      expect(broadcasts(gm_stream_of(party))).to be_empty
    end
  end

  describe "Périmètre : quand le MJ pose le point de départ, les fiches de la partie sans pion reçoivent leur " \
           "pion par le service de placement (même service que l'enregistrement de la carte)" do
    let!(:map) { create(:map_state, party: party, width: 6, height: 4, start_points: [], cells: editor_grid(6, 4)) }
    let!(:placed_sheet) { create(:character, party: party, user: player) }
    let!(:sheet_without_pawn) { create(:character, party: party, user: player_of_party(party)) }
    let!(:placed_pawn) { create(:token_position, map_state: map, character: placed_sheet, x: 5, y: 3) }

    before { sign_in_through_form(game_master) }

    it "places the sheet without pawn on the new start point" do
      patch_map(party, start_point: [ 2, 1 ])

      expect(response).to have_http_status(:success)
      expect(TokenPosition.where(character: sheet_without_pawn).pluck(:map_state_id, :x, :y)).to eq([ [ map.id, 2, 1 ] ])
    end

    it "neither moves nor duplicates the pawn of a sheet that already has one" do
      patch_map(party, start_point: [ 2, 1 ])

      expect(TokenPosition.where(character: placed_sheet).pluck(:id, :x, :y)).to eq([ [ placed_pawn.id, 5, 3 ] ])
    end

    it "calls TokenPosition.place_missing! with the edited map" do
      allow(TokenPosition).to receive(:place_missing!).and_call_original
      patch_map(party, start_point: [ 2, 1 ])

      expect(TokenPosition).to have_received(:place_missing!).with(an_object_having_attributes(id: map.id))
    end

    it "creates no pawn for a sheet of another party" do
      other_sheet = create(:character, party: other_party, user: other_table_player)
      patch_map(party, start_point: [ 2, 1 ])

      expect(TokenPosition.where(character: other_sheet)).not_to exist
    end
  end

  describe "Périmètre : paramètres en liste blanche, aucune autre donnée de la partie modifiable par cette route" do
    let!(:map) { twenty_by_twenty }

    before { sign_in_through_form(game_master) }

    it "ignores the publication date, the party and the cells sent as a whole grid" do
      patch_map(party, wall_batch.merge(published_at: "2026-11-01T09:00:00Z", party_id: other_party.id,
                                        cells: editor_grid(20, 20, { [ 0, 0 ] => "building" })))

      stored = MapState.find(map.id)
      expect([ stored.published_at, stored.party_id, stored.cells[0][0], stored.cells[1][1] ])
        .to eq([ nil, party.id, "empty", "wall" ])
    end

    it "changes no attribute of the party itself" do
      before = Party.where(id: party.id).pick(:name, :closed_at, :updated_at)
      patch_map(party, wall_batch.merge(name: "Renamed", party: { name: "Renamed" }))

      expect(Party.where(id: party.id).pick(:name, :closed_at, :updated_at)).to eq(before)
    end
  end
end
