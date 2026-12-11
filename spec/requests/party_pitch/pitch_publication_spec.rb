require "rails_helper"
require "json"

# Acceptance (ticket "Publication du Pitch par le MJ"), criteria 1, 4, 5, 6, 7
# and 8: private by default, frozen published version stored apart from the
# draft, publication again, final publication, state read by the game master.
# Contract at the top of spec/support/pitch_publication_helpers.rb.
RSpec.describe "Publishing the pitch of a party: published version and draft", type: :request do
  include AccountsHelpers
  include ActiveJob::TestHelper
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyPitchHelpers
  include PitchPublicationHelpers

  let(:version_a) { "Version A : une brume sur la lande" }
  let(:version_b) { "Version B : un dragon sous la colline" }

  let(:party) { ready_party(pitch: version_a) }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }

  around { |example| with_forgery_protection { with_test_queue_adapter { example.run } } }

  def player_tab_path = "/parties/#{party.id}/partie"

  # Publishes as the game master; leaves the game master signed in.
  def publish_as_game_master
    sign_in_through_form(game_master)
    post_pitch_publish(party)
    expect(response).to have_http_status(:success)
  end

  # Writes the draft through the existing update route, as the game master.
  def edit_draft(text)
    patch_pitch(party, party: { pitch: text })
    expect(pitch_of(party)).to eq(text)
  end

  def sign_out_and_in(account)
    reset!
    sign_in_through_form(account)
  end

  # The body as served, plus its unescaped text (attributes included).
  def body_contains?(fragment)
    response.body.include?(fragment) || CGI.unescapeHTML(response.body).include?(fragment) ||
      response.body.include?(fragment.to_json[1..-2])
  end

  describe "criterion 1: given a party whose pitch (« Une brume… ») is not published, the data served to a " \
           "player of the table (projection) and the HTTP answer of his Partie tab carry the pitch nowhere, " \
           "not even in a hidden element or an attribute" do
    let(:party) { ready_party(pitch: "Une brume recouvre la vallée des rois") }

    it "gives the player no pitch through the projection (nil, never the draft)" do
      expect(TableProjection.pitch(fresh(party))).to be_nil
      expect(TableProjection.pitch(fresh(party)).to_json).not_to include("brume")
    end

    it "carries the pitch nowhere in the HTTP answer of the Partie tab of the player" do
      sign_in_through_form(player)
      get player_tab_path

      expect(response).to have_http_status(:success)
      expect(body_contains?("Une brume")).to be(false)
      expect(body_contains?("vallée des rois")).to be(false)
    end
  end

  describe "criterion 4: given the game master and a draft « Version A » never published, when he publishes " \
           "the pitch, a published version « Version A » is stored with its publication date (UTC), the " \
           "draft, the Bible, the universe and the status are unchanged, and no generation job is enqueued" do
    before { sign_in_through_form(game_master) }

    it "stores the published version « Version A »" do
      post_pitch_publish(party)

      expect(response).to have_http_status(:success)
      expect(published?(party)).to be(true)
      expect(fresh(party).published_pitch).to eq(version_a)
    end

    it "stamps the publication date with the time of the request, in UTC" do
      travel_to(Time.utc(2026, 12, 6, 14, 30, 0)) { post_pitch_publish(party) }

      expect(fresh(party).pitch_published_at).to eq(Time.utc(2026, 12, 6, 14, 30, 0))
      expect(fresh(party).pitch_published_at.utc).to eq(Time.utc(2026, 12, 6, 14, 30, 0))
    end

    it "leaves the draft, the status, the universe and every other attribute (the Bible included) unchanged" do
      before_publication = attributes_outside_publication(party)

      post_pitch_publish(party)

      expect(response).to have_http_status(:success)
      expect(pitch_of(party)).to eq(version_a)
      expect(attributes_outside_publication(party)).to eq(before_publication)
    end

    it "enqueues no job and never calls the generation service" do
      allow(PartyGeneration).to receive(:launch)
      allow(PartyGeneration).to receive(:generate)

      expect { post_pitch_publish(party) }.not_to have_enqueued_job
      perform_enqueued_jobs

      expect(response).to have_http_status(:success)
      expect(PartyGeneration).not_to have_received(:launch)
      expect(PartyGeneration).not_to have_received(:generate)
    end
  end

  describe "criterion 5: given a published « Version A », when the game master changes his draft into " \
           "« Version B » without publishing again, the data served to a player carry « Version A » and " \
           "never « Version B »; once he publishes again, they carry « Version B » (contract of the projection: " \
           "no attribute of the party beyond its allow-list)" do
    before do
      publish_as_game_master
      edit_draft(version_b)
    end

    it "serves the player the published « Version A », never the draft « Version B »" do
      expect(table_pitch(party).fetch("text")).to eq(version_a)
      expect(table_pitch(party).to_json).not_to include("dragon")
    end

    it "keeps the stored published version on « Version A » while the draft is « Version B »" do
      expect(fresh(party).published_pitch).to eq(version_a)
      expect(pitch_of(party)).to eq(version_b)
    end

    it "never puts the draft « Version B » in the HTTP answer of the Partie tab of the player" do
      sign_out_and_in(player)
      get player_tab_path

      expect(response).to have_http_status(:success)
      expect(body_contains?("dragon sous la colline")).to be(false)
    end

    it "serves « Version B » to the player once the game master publishes again" do
      post_pitch_publish(party)

      expect(response).to have_http_status(:success)
      expect(table_pitch(party).fetch("text")).to eq(version_b)
      expect(fresh(party).published_pitch).to eq(version_b)
    end

    it "moves the publication date to the time of the new publication" do
      travel_to(Time.utc(2026, 12, 7, 9, 0, 0)) { post_pitch_publish(party) }

      expect(fresh(party).pitch_published_at).to eq(Time.utc(2026, 12, 7, 9, 0, 0))
    end

    it "contract: the player projection only holds keys of its allow-list (text, published_at)" do
      keys = table_pitch(party).keys

      expect(keys).to include("text")
      expect(keys - PitchPublicationHelpers::TABLE_PITCH_KEYS).to be_empty
    end

    it "contract: the player projection carries no other attribute of the party, nor any e-mail" do
      serialized = table_pitch(party).to_json
      stored = fresh(party)

      expect(serialized).not_to include(stored.name)
      expect(serialized).not_to match(/"(id|pitch|draft|status|universe_id|closed_at|created_at|updated_at)"/)
      [ game_master, player ].each { |account| expect(serialized).not_to include(account.email) }
    end
  end

  describe "criterion 6: given a party created before this ticket (migration applied) and a party newly " \
           "created, their publication state is « non publié »" do
    # A row as it existed before the migration: only the former columns are
    # written, every new column takes its database default.
    def legacy_party_id
      now = Time.utc(2026, 10, 1, 12, 0, 0)
      Party.insert!({ name: "Table d'avant", status: "ready", pitch: "Un ancien pitch déjà rédigé",
                      created_at: now, updated_at: now }, record_timestamps: false, returning: :id).rows.first.first
    end

    it "reads a party created before the migration as unpublished, its draft never copied as published version" do
      legacy = Party.find(legacy_party_id)

      expect(legacy.pitch_published?).to be(false)
      expect(legacy.published_pitch).to be_nil
      expect(legacy.pitch_published_at).to be_nil
      expect(TableProjection.pitch(legacy)).to be_nil
      expect(stringify(GmProjection.pitch(legacy)).fetch("state")).to eq("never_published")
    end

    it "reads a newly created party as unpublished" do
      created = create(:party, :ready, pitch: "Un pitch tout neuf")

      expect(created.reload.pitch_published?).to be(false)
      expect(created.published_pitch).to be_nil
      expect(created.pitch_published_at).to be_nil
      expect(TableProjection.pitch(created)).to be_nil
      expect(stringify(GmProjection.pitch(created)).fetch("state")).to eq("never_published")
    end
  end

  describe "criterion 7: given a published pitch, no route allows unpublishing it and a forged request " \
           "trying to erase the published version (DELETE, or PATCH with an empty published version) is " \
           "refused or ignored; the published version stays readable by the players" do
    before { publish_as_game_master }

    def expect_published_version_kept
      expect(published?(party)).to be(true)
      expect(fresh(party).published_pitch).to eq(version_a)
      expect(table_pitch(party).fetch("text")).to eq(version_a)
    end

    it "draws no DELETE route on the pitch and no unpublishing route (rails routes)" do
      pitch_routes = Rails.application.routes.routes.select { |route| route.path.spec.to_s.include?("pitch") }

      expect(pitch_routes.map(&:verb)).not_to include(match(/DELETE/))
      all_paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }
      expect(all_paths.grep(/unpublish|depubli|retract|withdraw/i)).to be_empty
      expect(pitch_routes.map { |route| route.path.spec.to_s }).to include(match(%r{/pitch/publish}))
    end

    it "keeps the published version after a forged DELETE on the publication route" do
      forged_request(:delete, publish_path(party))

      expect(response).not_to have_http_status(:success)
      expect_published_version_kept
    end

    it "keeps the published version after a forged DELETE on the pitch" do
      forged_request(:delete, pitch_path(party))

      expect(response).not_to have_http_status(:success)
      expect_published_version_kept
    end

    it "ignores an empty published version sent with the draft update (PATCH)" do
      forged_request(:patch, pitch_path(party),
                     params: { party: { pitch: version_a, published_pitch: "", pitch_published_at: "" } })

      expect_published_version_kept
      expect(fresh(party).pitch_published_at).not_to be_nil
    end

    it "ignores an empty published version sent alone with the draft update (PATCH)" do
      forged_request(:patch, pitch_path(party), params: { party: { published_pitch: "" } })

      expect_published_version_kept
    end

    it "ignores an empty published version sent as a parameter of the publication" do
      forged_request(:post, publish_path(party), params: { party: { published_pitch: "" }, published_pitch: "" })

      expect_published_version_kept
    end
  end

  describe "criterion 8: given the game master, his pitch data read before publication, right after " \
           "publication, then after a change of his draft say in turn « jamais publié », « publié, à jour » " \
           "(with the date) and « publié, brouillon différent de la version publiée »" do
    it "says « jamais publié » before any publication" do
      data = gm_pitch(party)

      expect(data.fetch("state")).to eq("never_published")
      expect(data.fetch("draft")).to eq(version_a)
      expect(data.fetch("published_text")).to be_nil
      expect(data.fetch("published_at")).to be_nil
    end

    it "says « publié, à jour » with the date right after the publication" do
      sign_in_through_form(game_master)
      travel_to(Time.utc(2026, 12, 6, 14, 30, 0)) { post_pitch_publish(party) }
      data = gm_pitch(party)

      expect(data.fetch("state")).to eq("up_to_date")
      expect(data.fetch("published_text")).to eq(version_a)
      expect(as_time(data.fetch("published_at"))).to eq(Time.utc(2026, 12, 6, 14, 30, 0))
    end

    it "says « publié, brouillon différent de la version publiée » once the draft changed" do
      publish_as_game_master
      edit_draft(version_b)
      data = gm_pitch(party)

      expect(data.fetch("state")).to eq("draft_differs")
      expect(data.fetch("draft")).to eq(version_b)
      expect(data.fetch("published_text")).to eq(version_a)
    end

    it "says « publié, à jour » again once the changed draft is published again" do
      publish_as_game_master
      edit_draft(version_b)
      post_pitch_publish(party)

      expect(gm_pitch(party).fetch("state")).to eq("up_to_date")
    end

    it "contract: the game master projection only holds keys of its allow-list" do
      expect(gm_pitch(party).keys - PitchPublicationHelpers::GM_PITCH_KEYS).to be_empty
      expect(gm_pitch(party).to_json).not_to include(game_master.email)
    end
  end
end
