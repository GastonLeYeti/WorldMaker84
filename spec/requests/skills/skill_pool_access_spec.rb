require "rails_helper"

# Acceptance (Trello qq4i8wcL "Modèle Skill"), criteria 1 (forged requests) and
# 2 (anonymous visitor). The ticket delivers no screen and no route: every
# request below is forged. The probed paths are the obvious candidates plus
# every application route whose path mentions a skill, so that a route added
# later is probed too.
RSpec.describe "Skill pool over HTTP", type: :request do
  include AccountsHelpers

  # Obvious paths a forged request would try, routed or not.
  def candidate_collections = %w[/skills /competences /univers/competences /admin/skills]

  let!(:pool) { [ create(:skill, name: "Perception"), create(:skill, name: "Stealth") ] }

  # Paths of the application routes that mention a skill, with :id replaced.
  def routed_skill_paths(verbs)
    Rails.application.routes.routes.filter_map do |route|
      path = route.path.spec.to_s.sub("(.:format)", "")
      next unless path.match?(/skill|competence/i)
      next unless verbs.any? { |verb| route.verb.to_s.include?(verb) }

      path.gsub(/:\w+/) { pool.first.id.to_s }
    end
  end

  # Every write a forged request can attempt: create on a collection, update
  # and destroy on a member, with the verbs Rails maps them to.
  def forged_writes
    collections = (candidate_collections + routed_skill_paths(%w[POST])).uniq
    members = (candidate_collections.map { |path| "#{path}/#{pool.first.id}" } +
               routed_skill_paths(%w[PATCH PUT DELETE])).uniq
    collections.map { |path| [ :post, path ] } +
      members.flat_map { |path| [ [ :patch, path ], [ :put, path ], [ :delete, path ] ] }
  end

  def snapshot = Skill.order(:id).map(&:attributes)

  def forge(verb, path)
    params = { skill: { name: "Forged", description: "forged" }, name: "Forged", id: pool.first.id }
    public_send(verb, path, params: params)
  end

  def sign_in(account)
    sign_in_via_form(email: account.email)
    expect(signed_in?).to be(true)
  end

  describe "criterion 1: given a signed-in account (game master or player), when it tries to create, " \
           "update or destroy a skill of the pool by a forged request, then the operation is refused and " \
           "the pool stays unchanged" do
    let(:game_master) { create(:universe).owner }
    let(:player) do
      create(:user).tap do |account|
        party = create(:party)
        create(:party_membership, :game_master, party: party, user: game_master)
        create(:party_membership, :player, party: party, user: account)
      end
    end

    it "relies on the Skill model, so that the pool really exists" do
      expect(Skill.count).to eq(2)
    end

    { "a game master" => :game_master, "a player" => :player }.each do |label, role|
      it "refuses every forged write of #{label} and leaves the pool unchanged" do
        sign_in(public_send(role))
        before = snapshot

        forged_writes.each do |verb, path|
          forge(verb, path)
          expect(response).not_to be_successful, "#{verb.upcase} #{path} answered #{response.status}"
          expect(snapshot).to eq(before), "#{verb.upcase} #{path} changed the pool"
        end
        expect(Skill.where(name: "Forged")).to be_empty
      end
    end
  end

  describe "criterion 2: given an anonymous visitor, when he tries to read the pool of skills, then he " \
           "gets no skill (redirected to the sign-in)" do
    it "relies on the Skill model, so that the pool really exists" do
      expect(Skill.count).to eq(2)
    end

    it "never serves a skill name to a visitor, on any candidate or routed read path" do
      reads = (candidate_collections + candidate_collections.map { |path| "#{path}/#{pool.first.id}" } +
               routed_skill_paths(%w[GET])).uniq

      reads.each do |path|
        get path
        expect(response).not_to be_successful, "GET #{path} answered #{response.status} to a visitor"
        expect(response.body).not_to include("Perception")
        expect(response.body).not_to include("Stealth")
      end
    end

    it "redirects a visitor to the sign-in on every routed read path of the pool" do
      routed_skill_paths(%w[GET]).each do |path|
        get path
        expect(response).to redirect_to(new_user_session_path), "GET #{path} answered #{response.status}"
      end
    end
  end
end
