require "rails_helper"

# Acceptance (ticket "Chargement cloisonné des ressources d'une partie"): one
# shared mechanism (concern PartyScoped) loads the party of the URL through the
# Pundit scope, reads the role from the membership, and looks child resources
# up inside that party only. Demonstrated on PartyMembership through test-only
# routes (spec/support/party_probe_routes.rb).
RSpec.describe "Party scoped loading", type: :party_loading do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party_a) { create_party("A") }
  let(:party_b) { create_party("B") }
  let(:gm_a) { create_account.tap { |account| join(party_a, account, gm_role) } }
  let(:player_a) { create_account.tap { |account| join(party_a, account, player_role) } }
  let(:gm_b) { create_account.tap { |account| join(party_b, account, gm_role) } }
  let(:stranger) { create_account }
  let(:missing_party_id) { 987_654_321 }

  around { |example| with_forgery_protection { example.run } }

  before do
    define_party_probe_routes
    [ gm_a, player_a, gm_b, stranger ]
  end

  after { Rails.application.reload_routes! }

  def membership_of(party, account) = PartyMembership.find_by!(party: party, user: account)
  def probe_path(party_id, suffix = "probe_memberships") = "/parties/#{party_id}/#{suffix}"
  def request_as(format, path)
    format == :json ? get(path, headers: PartyProbeRoutes::JSON_HEADERS) : get(path)
  end

  %i[html json].each do |format|
    describe "(#{format}) an account with no membership in party A" do
      before { sign_in_account(stranger) }

      it "gets 404 on a read under /parties/A" do
        request_as(format, probe_path(party_a.id))

        expect(response).to have_http_status(:not_found)
      end

      it "gets the very same response as for a party id that does not exist" do
        request_as(format, probe_path(party_a.id))
        foreign = [ response.status, response.body, response.media_type ]

        request_as(format, probe_path(missing_party_id))

        expect([ response.status, response.body, response.media_type ]).to eq(foreign)
      end

      it "gets 404, forged with a valid CSRF token, on a write under /parties/A, and nothing is modified" do
        target = membership_of(party_a, player_a)

        expect { delete_with_token(probe_path(party_a.id, "probe_memberships/#{target.id}"), format: format) }
          .not_to change(PartyMembership, :count)

        expect(response).to have_http_status(:not_found)
      end

      it "gets the same response on a write as for a party id that does not exist" do
        target = membership_of(party_a, player_a)
        delete_with_token(probe_path(party_a.id, "probe_memberships/#{target.id}"), format: format)
        foreign = [ response.status, response.body ]

        delete_with_token(probe_path(missing_party_id, "probe_memberships/#{target.id}"), format: format)

        expect([ response.status, response.body ]).to eq(foreign)
      end
    end

    describe "(#{format}) a member of parties A and B asking for a resource of B under the URL of A" do
      let(:account) { create_account.tap { |a| join(party_a, a, player_role); join(party_b, a, player_role) } }

      before { sign_in_account(account) }

      it "gets 404 even though the account has access to both parties" do
        request_as(format, probe_path(party_a.id, "probe_memberships/#{membership_of(party_b, gm_b).id}"))

        expect(response).to have_http_status(:not_found)
      end

      it "gets the same response as for a resource that does not exist at all" do
        request_as(format, probe_path(party_a.id, "probe_memberships/#{membership_of(party_b, gm_b).id}"))
        foreign = [ response.status, response.body ]

        request_as(format, probe_path(party_a.id, "probe_memberships/987654321"))

        expect([ response.status, response.body ]).to eq(foreign)
      end

      it "finds its own membership of A under the URL of A (control)" do
        request_as(format, probe_path(party_a.id, "probe_memberships/#{membership_of(party_a, account).id}"))

        expect(response).to have_http_status(:ok)
      end

      it "lists only the memberships of the party of the URL" do
        request_as(:json, probe_path(party_a.id))

        expect(JSON.parse(response.body)["ids"]).to match_array(party_a.party_memberships.pluck(:id))
      end

      it "cannot destroy a membership of B through the URL of A, nothing is modified" do
        sign_in_account(gm_a)

        expect { delete_with_token(probe_path(party_a.id, "probe_memberships/#{membership_of(party_b, gm_b).id}"), format: format) }
          .not_to change(PartyMembership, :count)
        expect(response).to have_http_status(:not_found)
      end
    end

    describe "(#{format}) an anonymous visitor under /parties/X" do
      it "is sent to sign-in (HTML) or gets 401 (JSON)" do
        request_as(format, probe_path(party_a.id))

        if format == :json
          expect(response).to have_http_status(:unauthorized)
        else
          expect(response).to redirect_to("/users/sign_in")
        end
      end

      it "does not load the party" do
        queries = []
        subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| queries << payload[:sql] }
        request_as(format, probe_path(party_a.id))
        ActiveSupport::Notifications.unsubscribe(subscriber)

        expect(queries.grep(/FROM "parties"/)).to be_empty
      end

      it "gets the same response for an existing party and for one that does not exist" do
        request_as(format, probe_path(party_a.id))
        existing = [ response.status, response.location, response.media_type ]

        request_as(format, probe_path(missing_party_id))

        expect([ response.status, response.location, response.media_type ]).to eq(existing)
      end
    end
  end

  describe "the role handed to the action, read from the membership of the party of the URL" do
    it "is the game master role for the game master of the party (200)" do
      sign_in_account(gm_a)
      request_as(:json, probe_path(party_a.id))

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["role"]).to eq(gm_role)
    end

    it "is the player role for a player of the party (200)" do
      sign_in_account(player_a)
      request_as(:json, probe_path(party_a.id))

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["role"]).to eq(player_role)
    end

    it "is also handed over in HTML" do
      sign_in_account(gm_a)
      request_as(:html, probe_path(party_a.id))

      expect(JSON.parse(response.body)["role"]).to eq(gm_role)
    end

    it "depends on the party of the URL, not on the account: game master of A is a player under B" do
      join(party_b, gm_a, player_role)
      sign_in_account(gm_a)

      request_as(:json, probe_path(party_a.id))
      role_in_a = JSON.parse(response.body)["role"]
      request_as(:json, probe_path(party_b.id))

      expect([ role_in_a, JSON.parse(response.body)["role"] ]).to eq([ gm_role, player_role ])
    end
  end

  describe "an action reserved to the game master, called by a player of the party" do
    before { sign_in_account(player_a) }

    %i[html json].each do |format|
      it "gets 404 in #{format} and nothing is modified" do
        target = membership_of(party_a, gm_a)

        expect { delete_with_token(probe_path(party_a.id, "probe_memberships/#{target.id}"), format: format) }
          .not_to change(PartyMembership, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "an action reserved to the game master, called by the game master of the party (control)" do
    before { sign_in_account(gm_a) }

    it "is accepted for the game master of the party" do
      target = membership_of(party_a, player_a)

      expect { delete_with_token(probe_path(party_a.id, "probe_memberships/#{target.id}")) }
        .to change(PartyMembership, :count).by(-1)
    end
  end

  describe "a malformed party id" do
    before { sign_in_account(player_a) }

    [ "abc", "-1", "0", "99999999999999999999999999", "1.5", "%20", "1%20OR%201=1", "%00" ].each do |bad_id|
      %i[html json].each do |format|
        it "answers 404, never 500, for #{bad_id.inspect} in #{format}" do
          request_as(format, "/parties/#{bad_id}/probe_memberships")

          expect(response).to have_http_status(:not_found)
        end
      end
    end

    it "answers 404 on a malformed child resource id as well" do
      request_as(:json, probe_path(party_a.id, "probe_memberships/abc"))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "every application route under /parties/:party_id" do
    let(:party_routes) do
      Rails.application.reload_routes!
      Rails.application.routes.routes.select { |route| route.path.spec.to_s.include?("/parties/:party_id") }
    end

    # Why the party of the URL is really loaded: a controller can include
    # PartyScoped and still `skip_before_action :load_party`.
    def scoping_problem(klass)
      return "does not include PartyScoped" unless klass.include?(PartyScoped)

      active = klass._process_action_callbacks.any? { |callback| callback.kind == :before && callback.filter == :load_party }
      "includes PartyScoped but its :load_party before_action is skipped or removed" unless active
    end

    it "is served by a controller that includes PartyScoped, with its :load_party callback active" do
      unscoped = party_routes.filter_map do |route|
        name = route.defaults[:controller]
        next "#{route.path.spec} has no controller (redirect or mounted app)" if name.nil?

        klass = "#{name}_controller".camelize.constantize
        problem = scoping_problem(klass)
        "#{route.path.spec} -> #{klass} #{problem}" if problem
      end

      expect(unscoped).to be_empty, unscoped.join("\n")
    end

    describe "the guard itself (mutation check on throwaway controllers)" do
      it "accepts a controller that includes PartyScoped untouched" do
        controller = Class.new(ApplicationController) { include PartyScoped }

        expect(scoping_problem(controller)).to be_nil
      end

      it "rejects a controller that includes PartyScoped then skips :load_party" do
        controller = Class.new(ApplicationController) do
          include PartyScoped
          skip_before_action :load_party
        end

        expect(scoping_problem(controller)).to match(/:load_party before_action is skipped/)
      end

      it "rejects a controller that does not include PartyScoped" do
        expect(scoping_problem(Class.new(ApplicationController))).to match(/does not include PartyScoped/)
      end
    end
  end

  describe "the shared mechanism" do
    it "lives in the PartyScoped concern, which loads the party through policy_scope" do
      source = Rails.root.join("app/controllers/concerns/party_scoped.rb")

      expect(source).to exist
      expect(source.read).to match(/policy_scope\(Party\)/)
    end

    it "never loads the party with Party.find(params[...])" do
      source = Rails.root.join("app/controllers/concerns/party_scoped.rb")

      expect(source.exist? && source.read).not_to match(/Party\.(find|find_by|where)\b/)
    end

    it "is documented as mandatory for every party resource in docs/architecture.md" do
      expect(Rails.root.join("docs/architecture.md").read).to match(/PartyScoped/)
    end
  end
end
