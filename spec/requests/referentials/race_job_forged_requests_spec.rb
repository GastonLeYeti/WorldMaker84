require "rails_helper"

# Acceptance (Trello ZIasTWZS "Modèles Race et Métier"), criteria 1 and 2 over
# HTTP. The ticket delivers no screen and no route: every request below is
# forged. The probed paths are the obvious candidates plus every application
# route whose path mentions races, jobs or métiers, so that a route added
# later is probed too (and must then answer 404, or the sign-in redirection
# for a visitor).
RSpec.describe "Races and jobs over forged requests", type: :request do
  include AccountsHelpers

  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let(:universe_a) { create(:universe, owner: gm_a) }
  let(:official) { create(:universe, :official) }
  let!(:race_a) { create(:race, universe: universe_a, name: "Secret race of A") }
  let!(:job_a) { create(:job, universe: universe_a, name: "Secret job of A") }
  let!(:official_race) { create(:race, universe: official, name: "Official race") }
  let!(:official_job) { create(:job, universe: official, name: "Official job") }

  # Obvious paths a forged request would try, routed or not.
  def candidate_collections(universe)
    %w[races jobs metiers].flat_map do |kind|
      [ "/#{kind}", "/universes/#{universe.id}/#{kind}", "/univers/#{universe.id}/#{kind}" ]
    end
  end

  # Application routes mentioning races, jobs or métiers, ids filled in.
  def routed_paths(verbs, universe, record)
    Rails.application.routes.routes.filter_map do |route|
      path = route.path.spec.to_s.sub("(.:format)", "")
      next unless path.match?(%r{/(races|jobs|metiers)(/|\z)})
      next unless verbs.any? { |verb| route.verb.to_s.include?(verb) }

      path.gsub(/:universe_id|:univers_id/, universe.id.to_s).gsub(/:\w+/, record.id.to_s)
    end
  end

  def member_paths(universe, record)
    candidate_collections(universe).map { |path| "#{path}/#{record.id}" } +
      routed_paths(%w[GET PATCH PUT DELETE], universe, record)
  end

  def snapshot
    { races: Race.order(:id).map(&:attributes), jobs: Job.order(:id).map(&:attributes),
      universes: Universe.order(:id).map(&:attributes) }
  end

  def forged_params
    attributes = { name: "Forged", own_skill: "Forged.", strength_modifier: 9 }
    { race: attributes, job: attributes }.merge(attributes)
  end

  # Sends every forged read and write against a record of `universe`.
  def forge_all(universe, record)
    calls = (candidate_collections(universe) + routed_paths(%w[POST], universe, record)).uniq.map { |path| [ :post, path ] }
    member_paths(universe, record).uniq.each do |path|
      calls += [ [ :get, path ], [ :patch, path ], [ :put, path ], [ :delete, path ] ]
    end
    calls.map do |verb, path|
      public_send(verb, path, params: (verb == :get ? {} : forged_params))
      [ verb, path, response ]
    end
  end

  def sign_in(account)
    sign_in_via_form(email: account.email)
    expect(signed_in?).to be(true)
  end

  describe "criterion 1: given a race or a job of a universe of game master A, when game master B or a " \
           "visitor loads it or tries to change it by a forged request, then the request answers 404 " \
           "(visitor: redirected to the sign-in) and nothing is changed" do
    it "answers game master B with a refusal on every forged request, never the record, nothing changed" do
      sign_in(gm_b)
      before = snapshot

      [ race_a, job_a ].each do |record|
        forge_all(universe_a, record).each do |verb, path, answer|
          expect(answer).not_to be_successful, "#{verb.upcase} #{path} answered #{answer.status}"
          expect(answer.body).not_to include("Secret")
        end
      end

      expect(snapshot).to eq(before)
      expect(Race.where(name: "Forged")).to be_empty
      expect(Job.where(name: "Forged")).to be_empty
    end

    it "answers 404 to game master B on every routed read path of a race or a job of A" do
      sign_in(gm_b)

      [ race_a, job_a ].each do |record|
        routed_paths(%w[GET], universe_a, record).each do |path|
          get path
          expect(response).to have_http_status(:not_found), "GET #{path} answered #{response.status}"
        end
      end
    end

    it "never serves nor changes a race or a job to a visitor, redirected to the sign-in on routed paths" do
      before = snapshot

      [ race_a, job_a ].each do |record|
        forge_all(universe_a, record).each do |verb, path, answer|
          expect(answer).not_to be_successful, "#{verb.upcase} #{path} answered #{answer.status}"
          expect(answer.body).not_to include("Secret")
        end
        routed_paths(%w[GET], universe_a, record).each do |path|
          get path
          expect(response).to redirect_to(new_user_session_path), "GET #{path} answered #{response.status}"
        end
      end

      expect(snapshot).to eq(before)
    end
  end

  describe "criterion 2: given a race or a job of an official universe, when a game master tries to " \
           "create, update or destroy it in that universe by a forged request, then it is refused and the " \
           "official universe stays unchanged" do
    it "refuses every forged write of a game master and leaves the official universe unchanged" do
      sign_in(gm_a)
      before = snapshot

      [ official_race, official_job ].each do |record|
        forge_all(official, record).each do |verb, path, answer|
          next if verb == :get

          expect(answer).not_to be_successful, "#{verb.upcase} #{path} answered #{answer.status}"
        end
      end

      expect(snapshot).to eq(before)
      expect(Race.where(universe: official).count).to eq(1)
      expect(Job.where(universe: official).count).to eq(1)
    end
  end
end
