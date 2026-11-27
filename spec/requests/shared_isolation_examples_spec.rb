require "rails_helper"

# Acceptance (ticket "Exemples partagés RSpec de la matrice de cloisonnement").
# The tool is the shared example group "une ressource cloisonnée à la partie".
#
# Contract asked of the developer (stated in the ticket comment). The including
# context overrides these `let`s:
# - request_verb          :get, :post, :patch or :delete
# - request_format        :html (default) or :json
# - path_for_party        ->(party) { "/parties/#{party.id}/..." } (the resource
#                         it targets belongs to that party)
# - allowed_roles         :members (player and game master succeed) or :gm_only
# - unchanged_data        -> { value } read before and after a refused mutation
#                         (required for non-GET verbs)
# - other_party_resource_path (optional)
#                         ->(party, other_party) { path under the URL of `party`
#                         of a resource that belongs to `other_party` }
# The shared examples provide the five profiles and their data: `party`,
# `other_party`, `game_master`, `player`, `stranger`, `other_table_player`, the
# anonymous visitor, and sign in through the real form. Each profile yields at
# least one example whose description contains its name: « anonyme »,
# « étranger », « joueur d'une autre table », « joueur », « MJ »; the
# cross-party child profile contains « ressource d'une autre partie ».
RSpec.describe "Shared examples of the isolation matrix", type: :isolation_matrix do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyProbeRoutes
  include NestedRspec

  before { define_isolation_probes }
  after { Rails.application.reload_routes! }

  def run_matrix(path:, verb: :get, format: :html, roles: :members, other: nil)
    path_lambda = path
    other_lambda = other
    run_nested_group("matrix") do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_verb) { verb }
        let(:request_format) { format }
        let(:path_for_party) { path_lambda }
        let(:allowed_roles) { roles }
        let(:unchanged_data) { -> { PartyMembership.count } }
        let(:other_party_resource_path) { other_lambda } if other_lambda
      end
    end
  end

  def membership_id(party) = party.party_memberships.order(:id).first.id
  def probe_path(name) = ->(party) { "/parties/#{party.id}/#{name}/#{membership_id(party)}" }
  def foreign_child_path(name) = ->(party, other_party) { "/parties/#{party.id}/#{name}/#{membership_id(other_party)}" }

  def names(list) = list.map(&:full_description)
  def failed_for(outcome, pattern) = names(outcome.failed).grep(pattern)

  describe "applied to correctly isolated demonstration routes (read and write, HTML and JSON)" do
    [
      [ :get, "probe_memberships", :members ],
      [ :delete, "probe_memberships", :gm_only ]
    ].each do |verb, name, roles|
      %i[html json].each do |format|
        context "#{verb.upcase} #{name} in #{format}" do
          let(:outcome) do
            run_matrix(path: probe_path(name), verb: verb, format: format, roles: roles, other: foreign_child_path(name))
          end

          it "passes every example" do
            expect(outcome.examples).not_to be_empty
            expect(names(outcome.failed)).to be_empty
          end

          it "produces at least one example for each of the five profiles" do
            descriptions = names(outcome.passed)

            expect(descriptions.grep(/anonyme/)).not_to be_empty
            expect(descriptions.grep(/étranger/)).not_to be_empty
            expect(descriptions.grep(/joueur d'une autre table/)).not_to be_empty
            expect(descriptions.grep(/joueur(?! d'une autre table)/)).not_to be_empty
            expect(descriptions.grep(/\bMJ\b/)).not_to be_empty
          end

          it "includes the profile « ressource d'une autre partie »" do
            expect(names(outcome.passed).grep(/ressource d'une autre partie/)).not_to be_empty
          end
        end
      end
    end
  end

  describe "applied to a deliberately vulnerable route (resource loaded by its identifier alone)" do
    let(:outcome) { run_matrix(path: probe_path("vulnerable_memberships")) }

    it "fails the examples of the « étranger » profile" do
      expect(failed_for(outcome, /étranger/)).not_to be_empty
    end

    it "fails the examples of the « joueur d'une autre table » profile" do
      expect(failed_for(outcome, /joueur d'une autre table/)).not_to be_empty
    end

    it "keeps the anonymous profile green (authentication is still required)" do
      expect(failed_for(outcome, /anonyme/)).to be_empty
    end

    it "fails the same way for a vulnerable write, and the data is reported as modified" do
      write = run_matrix(path: probe_path("vulnerable_memberships"), verb: :delete, roles: :gm_only)

      expect(failed_for(write, /étranger/)).not_to be_empty
      expect(failed_for(write, /joueur d'une autre table/)).not_to be_empty
    end
  end

  describe "applied to a route that finds the child outside the party of the URL" do
    it "fails the « ressource d'une autre partie » examples" do
      outcome = run_matrix(path: probe_path("unscoped_child_memberships"),
                           other: foreign_child_path("unscoped_child_memberships"))

      expect(failed_for(outcome, /ressource d'une autre partie/)).not_to be_empty
    end
  end

  describe "refused profile on a mutation route" do
    it "checks the expected status: a refusal answered with 200 fails" do
      outcome = run_matrix(path: probe_path("vulnerable_memberships"), verb: :delete, roles: :gm_only)

      expect(outcome.failed).not_to be_empty
    end

    it "checks that the targeted data did not change: a 404 that still mutates fails" do
      outcome = run_matrix(path: probe_path("mutating_refusals"), verb: :delete, roles: :gm_only)

      expect(failed_for(outcome, /étranger|joueur d'une autre table/)).not_to be_empty
    end
  end

  describe "the « MJ seulement » and « membres » parameters" do
    it "expects the player in 404 and the game master in success when declared gm_only (fails on a members route)" do
      outcome = run_matrix(path: probe_path("probe_memberships"), roles: :gm_only)

      expect(failed_for(outcome, /joueur(?! d'une autre table)/)).not_to be_empty
      expect(failed_for(outcome, /\bMJ\b/)).to be_empty
    end

    it "expects the player in 404 when declared gm_only (passes on a gm only route)" do
      outcome = run_matrix(path: probe_path("probe_memberships"), verb: :delete, roles: :gm_only)

      expect(names(outcome.failed)).to be_empty
    end

    it "expects both the player and the game master to succeed when declared members (fails on a gm only route)" do
      outcome = run_matrix(path: probe_path("probe_memberships"), verb: :delete, roles: :members)

      expect(failed_for(outcome, /joueur(?! d'une autre table)/)).not_to be_empty
    end
  end

  describe "docs/strategie-tests.md" do
    let(:doc) { Rails.root.join("docs/strategie-tests.md").read }

    it "names the shared examples" do
      expect(doc).to include("une ressource cloisonnée à la partie")
    end

    it "describes their parameters" do
      expect(doc).to match(/request_verb/)
      expect(doc).to match(/allowed_roles/)
      expect(doc).to match(/unchanged_data/)
    end

    it "gives an example call (it_behaves_like)" do
      expect(doc).to match(/it_behaves_like\s+["']une ressource cloisonnée à la partie["']/)
    end
  end
end
