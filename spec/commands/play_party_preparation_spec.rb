require "rails_helper"
require "rake"

RSpec::Matchers.define_negated_matcher :not_change, :change unless RSpec::Matchers.method_defined?(:not_change)

# Party prepared for a game at home by the play:prepare task.
RSpec.describe PlayPartyPreparation do
  let(:seed_folder) { Rails.root.join("spec/fixtures/seeds/monde-d-essai") }
  let(:official) { UniverseSeedLoader.load!(seed_folder) }
  let!(:game_master) { create(:user, pseudo: "Gaston", email: "mj.prive@exemple.test") }

  before { |example| official unless example.metadata[:without_official_universe] }

  def prepare(**options) = described_class.new(game_master_id: game_master.readable_id, seed: 42, **options).call

  describe "first preparation" do
    subject(:result) { prepare }

    let(:party) { result.party }

    it "creates the ready party led by the designated account" do
      expect(result.created).to be(true)
      expect(party).to have_attributes(name: "Les Cendres de Valmorne", status: "ready", closed_at: nil)
      expect(party.party_memberships.map { |membership| [ membership.user_id, membership.role ] }).to eq([ [ game_master.id, "gm" ] ])
    end

    it "copies the official universe for the party instead of sharing it" do
      universe = party.universe

      expect(universe).not_to eq(official)
      expect(universe).to have_attributes(official: false, owner_id: game_master.id, name: official.name)
      expect(universe.races.pluck(:name)).to match_array(official.races.pluck(:name))
      expect(universe.jobs.count).to eq(official.jobs.count)
      expect(official.reload.races.count).to be_positive
    end

    it "publishes the pitch" do
      expect(party.pitch_published?).to be(true)
      expect(party.published_pitch).to eq(party.pitch)
      expect(party.published_pitch).to include("Valmorne")
    end

    it "generates a 40 x 30 forest map and publishes it" do
      map = party.map_state

      expect(map).to have_attributes(width: 40, height: 30)
      expect(map.published_at).to be_present
      expect(map.cells).to eq(MapGen::Generator.call(width: 40, height: 30, ambiance: "forest", cities: 1, density: 50, seed: 42).cells)
    end

    it "leaves an active party code and a usable TV link" do
      expect(PartyInvitation.active_code_of(party).code).to eq(result.code)
      expect(result.code).to match(/\A[A-Za-z0-9]{16}\z/)
      expect(TvLink.find_usable_by_secret(result.tv_slug.split("-").last).party).to eq(party)
    end
  end

  describe "running it again" do
    it "reports the existing party and creates nothing" do
      first = prepare

      expect { @second = prepare }.not_to change { [ Party.count, Universe.count, MapState.count, PartyInvitation.count, TvLink.count ] }
      expect(@second).to have_attributes(created: false, party: first.party, code: first.code, tv_slug: nil)
    end

    it "creates a new party only when asked explicitly" do
      first = prepare

      second = prepare(recreate: true)
      expect(second.created).to be(true)
      expect(second.party).not_to eq(first.party)
    end

    it "prepares a new party once the previous one is closed" do
      first = prepare
      first.party.close

      expect(prepare.party).not_to eq(first.party)
    end
  end

  describe "game master account" do
    it "accepts the readable identifier without its leading # and in lowercase" do
      result = described_class.new(game_master_id: game_master.readable_id.delete("#").downcase, seed: 1).call

      expect(result.game_master).to eq(game_master)
    end

    [ nil, "", "#ZZZ-0000" ].each do |identifier|
      it "stops with a clear message and creates nothing when the account #{identifier.inspect} does not exist" do
        expect { described_class.new(game_master_id: identifier).call }
          .to raise_error(described_class::Failure, /identifiant|MJ=/)
          .and(not_change { [ User.count, Party.count, Universe.count ] })
      end
    end
  end

  describe "official universe" do
    it "requires a choice when several official universes are loaded" do
      Universe.create!(name: "Autre monde", official: true)

      expect { prepare }.to raise_error(described_class::Failure, /UNIVERS=.*Autre monde.*Monde d'essai/)
      expect(prepare(universe_name: "Monde d'essai").party.universe.name).to eq("Monde d'essai")
    end

    it "stops when no official universe is loaded", :without_official_universe do
      expect { prepare }.to raise_error(described_class::Failure, /UNIVERS_DOSSIER/)
    end
  end

  describe "play:prepare task" do
    before(:context) do
      Rake::Task.define_task(:environment)
      load Rails.root.join("lib/tasks/play.rake")
    end

    after { Rake::Task["play:prepare"].reenable }

    def run_task(env)
      previous = env.keys.index_with { |key| ENV[key] }
      env.each { |key, value| ENV[key] = value }
      capture_output { Rake::Task["play:prepare"].invoke }
    ensure
      previous.each { |key, value| ENV[key] = value }
    end

    def capture_output
      original = $stdout
      $stdout = StringIO.new
      yield
      $stdout.string
    ensure
      $stdout = original
    end

    it "prints the code and the TV link but never the e-mail address" do
      output = run_task("MJ" => game_master.readable_id)
      party = Party.last

      expect(output).to include("Les Cendres de Valmorne", game_master.readable_id, PartyInvitation.active_code_of(party).code)
      expect(output).to match(%r{http://localhost:\d+/tv/\S+})
      expect(output).not_to include(game_master.email)
      expect(output).not_to include("@")
    end

    it "loads the official universe of UNIVERS_DOSSIER through the seed loader", :without_official_universe do
      run_task("MJ" => game_master.readable_id, "UNIVERS_DOSSIER" => seed_folder.to_s)

      expect(Universe.where(official: true).pluck(:name)).to eq([ "Monde d'essai" ])
      expect(Party.last.universe).to have_attributes(name: "Monde d'essai", official: false)
    end

    it "aborts with the message when the account is missing" do
      expect { run_task("MJ" => "#ZZZ-0000") }.to raise_error(SystemExit) { |exit| expect(exit.status).not_to eq(0) }
        .and output(/play:prepare : Aucun compte/).to_stderr
    end
  end
end
