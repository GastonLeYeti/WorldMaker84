require "rails_helper"

# Acceptance (ticket "Code de partie partageable"), criteria 2 to 4 and the
# security requirements 2, 3 and 6: a signed-in player joins a party with its
# code; every invalid code gets the very same answer; the code never travels in
# a URL nor leaks. The contract is at the top of spec/support/party_code_helpers.rb.
RSpec.describe "Party code: joining a party", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyCodeHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:game_master) { gm_of(party) }
  let!(:code) { issue_code_for(party, game_master) }
  let(:joiner) { create(:user) }
  let(:invalid_message) { I18n.t("party_code.errors.invalid", locale: :fr, raise: true) }

  around { |example| with_forgery_protection { example.run } }

  # Status and body of the refusal, to compare the cases byte for byte.
  def refusal_of(entered)
    post_join(entered)
    [ response.status, response.body ]
  end

  describe "a valid code" do
    before { sign_in_through_form(joiner) }

    it "makes the player a member with the player role, and answers without the code" do
      post_join(code)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to eq("membership" => { "party_id" => party.id, "role" => "player" })
      expect(party.reload.role_of(joiner)).to eq(player_role)
      expect(response.body).not_to include(code)
    end

    it "creates no duplicate when the same player enters the code twice" do
      post_join(code)
      post_join(code)

      expect(response.status).to be < 500
      expect(PartyMembership.where(party_id: party.id, user_id: joiner.id).count).to eq(1)
      expect(party.reload.role_of(joiner)).to eq(player_role)
    end

    it "leaves the game master's role unchanged when he enters his own code" do
      sign_in_through_form(game_master)

      post_join(code)

      expect(response.status).to be < 500
      expect(party.reload.role_of(game_master)).to eq(gm_role)
      expect(PartyMembership.where(party_id: party.id, user_id: game_master.id).count).to eq(1)
    end

    it "keeps the code reusable for the other players" do
      post_join(code)
      sign_in_through_form(create(:user))
      post_join(code)

      expect(response).to have_http_status(:created)
      expect(pending_codes(party).pluck(:code)).to eq([ code ])
    end
  end

  describe "an invalid code: one single answer, no clue, no membership" do
    before { sign_in_through_form(joiner) }

    it "answers 422 with the message 'code invalide' for an unknown code" do
      status, body = refusal_of("Zz9Zz9Zz9Zz9Zz9Z")

      expect(status).to eq(422)
      expect(body).to include(invalid_message)
      expect(membership_of(party, joiner)).to be_nil
    end

    it "gives the same answer for unknown, revoked, regenerated, closed-party and full-party codes" do
      unknown = refusal_of("Zz9Zz9Zz9Zz9Zz9Z")

      revoked_party = create(:party, :ready)
      revoked = issue_code_for(revoked_party, gm_of(revoked_party))
      PartyInvitation.where(code: revoked).update_all(state: PartyInvitation.states.fetch("revoked"))
      regenerated_party = create(:party, :ready)
      regenerator = gm_of(regenerated_party)
      regenerated = issue_code_for(regenerated_party, regenerator)
      issue_code_for(regenerated_party, regenerator)
      closed_party = create(:party, :ready)
      closed = issue_code_for(closed_party, gm_of(closed_party))
      close_directly(closed_party)
      full_party = create(:party, :ready)
      full = issue_code_for(full_party, gm_of(full_party))
      fill_party(full_party, 10)

      answers = [ revoked, regenerated, closed, full ].map { |entered| refusal_of(entered) }

      expect(unknown.first).to eq(422)
      expect(answers).to all(eq(unknown))
      expect(membership_of(full_party, joiner)).to be_nil
      expect(membership_of(closed_party, joiner)).to be_nil
    end

    it "answers a missing, empty or oversized code like an unknown one" do
      unknown = refusal_of("Zz9Zz9Zz9Zz9Zz9Z")

      post join_path, params: {}, headers: json_headers(page_csrf_token)
      missing = [ response.status, response.body ]
      empty = refusal_of("")
      oversized = refusal_of("A" * 5000)

      expect(unknown.first).to eq(422)
      expect([ missing, empty, oversized ]).to all(eq(unknown))
    end

    it "only searches pending codes of kind code: a nominative invitation id is no code" do
      invitee = create(:user)
      invitation = create(:party_invitation, party: party, creator: game_master, invited_user: invitee)
      unknown = refusal_of("Zz9Zz9Zz9Zz9Zz9Z")

      expect(unknown.first).to eq(422)
      expect(refusal_of(invitation.id.to_s)).to eq(unknown)
      expect(membership_of(party, joiner)).to be_nil
    end

    it "keeps the player out of a full party (10 players) and creates no membership" do
      fill_party(party, 10)

      post_join(code)

      expect(response).to have_http_status(:unprocessable_content)
      expect(party.party_memberships.where(role: PartyMembership.roles.fetch(player_role)).count).to eq(10)
      expect(membership_of(party, joiner)).to be_nil
    end

    it "accepts the 10th player of a party that holds 9" do
      fill_party(party, 9)

      post_join(code)

      expect(response).to have_http_status(:created)
    end
  end

  describe "visitors and forged requests" do
    it "sends a visitor to the sign-in page (or 401) without consuming the code or creating a membership" do
      get "/users/sign_in"
      token = response.body[/name="csrf-token" content="([^"]+)"/, 1]
      before = code_rows

      post_join(code, token: token)

      expect(response.status == 401 || response.redirect?).to be(true)
      expect(code_rows).to eq(before)
      expect(PartyMembership.where(party_id: party.id).count).to eq(1)
    end

    it "refuses a signed-in request without a CSRF token and creates no membership" do
      sign_in_through_form(joiner)

      post join_path, params: { code: code }, headers: { "ACCEPT" => "application/json" }

      expect(response).not_to be_successful
      expect(membership_of(party, joiner)).to be_nil
    end
  end

  describe "the code never travels in a URL and is never logged" do
    before { sign_in_through_form(joiner) }

    it "has no route carrying the code in the path" do
      expect { Rails.application.routes.recognize_path("/parties/join/#{code}", method: :post) }
        .to raise_error(ActionController::RoutingError)
      expect { Rails.application.routes.recognize_path("/parties/#{code}", method: :post) }
        .to raise_error(ActionController::RoutingError)
    end

    it "does not join a party through a GET carrying the code in the query string" do
      get join_path, params: { code: code }, headers: { "ACCEPT" => "application/json" }

      expect(response).not_to have_http_status(:created)
      expect(membership_of(party, joiner)).to be_nil
    end

    it "writes the code nowhere in the application log, whether valid or not" do
      log = StringIO.new
      Rails.logger.broadcast_to(ActiveSupport::Logger.new(log))
      token = page_csrf_token

      post_join("Zz9Zz9Zz9Zz9Zz9Z", token: token)
      post_join(code, token: token)

      expect(log.string).not_to include(code)
      expect(log.string).not_to include("Zz9Zz9Zz9Zz9Zz9Z")
    end
  end

  describe "the code is shown to the game master only" do
    it "appears in no answer to a member, a stranger or the game master's party pages" do
      member = player_of(party)
      [ member, joiner ].each do |account|
        sign_in_through_form(account)
        post_join(code)
        get "/parties/#{party.id}/partie", headers: { "ACCEPT" => "application/json" }
        expect(response.body).not_to include(code)
      end
    end

    it "is absent from the serialization of an invitation" do
      invitation = PartyInvitation.find_by(code: code)

      expect(invitation.serializable_hash.to_json).not_to include(code)
    end
  end
end
