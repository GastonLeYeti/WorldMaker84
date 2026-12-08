require "rails_helper"

# Acceptance (ticket "Lien du mode TV"): who may open, cut, regenerate and
# extend the link (game master of the party only), CSRF, and read-only link.
RSpec.describe "TV link management authorization", type: :request do
  include AccountsHelpers
  include TvLinkHelpers

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:gm) { create(:user) }
  let(:player) { create(:user) }
  let(:stranger) { create(:user) }
  let(:gm_of_other_table) { create(:user) }
  let(:other_party) { create(:party) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: player)
    create(:party_membership, :game_master, party: other_party, user: gm_of_other_table)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  # [verb, path suffix] of the four management actions.
  ACTIONS = {
    "open" => [ :post, "" ],
    "cut" => [ :delete, "" ],
    "regenerate" => [ :post, "/regenerate" ],
    "extend" => [ :post, "/extend" ]
  }.freeze

  def attempt(session, action, token:)
    verb, suffix = ACTIONS.fetch(action)
    api(session, verb, "#{link_path(party)}#{suffix}", token: token)
  end

  describe "an actor who is not the game master of the party (valid CSRF token)" do
    let!(:opened) { open_link(party, gm) }

    ACTIONS.each_key do |action|
      it "gives a stranger 404 on '#{action}' and leaves the link untouched" do
        around_state = link_state(party)
        with_forgery_protection do
          session = open_session
          login(session, stranger)

          expect(attempt(session, action, token: meta_csrf_token(session))).to have_http_status(:not_found)
        end

        expect(link_state(party)).to eq(around_state)
      end

      it "gives the game master of another table 404 on '#{action}' and leaves the link untouched" do
        before_state = link_state(party)
        with_forgery_protection do
          session = open_session
          login(session, gm_of_other_table)

          expect(attempt(session, action, token: meta_csrf_token(session))).to have_http_status(:not_found)
        end

        expect(link_state(party)).to eq(before_state)
      end

      it "refuses a player of the party on '#{action}' (denied by the authorization) and leaves the link untouched" do
        before_state = link_state(party)
        with_forgery_protection do
          session = open_session
          login(session, player)

          response = attempt(session, action, token: meta_csrf_token(session))

          expect(response.status).to be_in([ 403, 404 ])
        end

        expect(link_state(party)).to eq(before_state)
      end

      it "sends a visitor to the sign-in page on '#{action}' and leaves the link untouched" do
        before_state = link_state(party)
        verb, suffix = ACTIONS.fetch(action)
        with_forgery_protection do
          session = open_session
          token = meta_csrf_token(session)
          session.public_send(verb, "#{link_path(party)}#{suffix}", params: { authenticity_token: token })

          expect(session.response).to be_redirect
          expect(session.response.location).to include("/users/sign_in")
        end

        expect(link_state(party)).to eq(before_state)
      end
    end

    it "answers a stranger exactly like an unknown party (no trace of the table)" do
      with_forgery_protection do
        session = open_session
        login(session, stranger)
        token = meta_csrf_token(session)

        foreign = api(session, :post, link_path(party), token: token)
        unknown = api(session, :post, "/parties/#{party.id + 1_000_000}/tv_link", token: token)

        expect(foreign.status).to eq(unknown.status)
        expect(comparable_body(foreign)).to eq(comparable_body(unknown))
      end
    end
  end

  describe "the game master of the party" do
    it "may open, regenerate, extend and cut its link with a valid CSRF token" do
      with_forgery_protection do
        session = open_session
        login(session, gm)
        token = meta_csrf_token(session)

        %w[open regenerate extend cut].each do |action|
          expect(attempt(session, action, token: token)).to be_successful, "#{action} refused"
        end
      end
    end
  end

  describe "CSRF on the game master mutations (forgery protection enabled)" do
    let!(:opened) { open_link(party, gm) }

    %w[open cut regenerate extend].each do |action|
      it "rejects '#{action}' without a CSRF token and changes nothing" do
        before_state = link_state(party)
        with_forgery_protection do
          session = open_session
          login(session, gm)

          expect(attempt(session, action, token: nil)).to have_http_status(:unprocessable_content)
        end

        expect(link_state(party)).to eq(before_state)
      end

      it "rejects '#{action}' with a forged CSRF token and changes nothing" do
        before_state = link_state(party)
        with_forgery_protection do
          session = open_session
          login(session, gm)

          expect(attempt(session, action, token: "forged-token")).to have_http_status(:unprocessable_content)
        end

        expect(link_state(party)).to eq(before_state)
      end
    end
  end

  describe "the link only opens reading: no mutation carries a link secret" do
    let!(:opened) { open_link(party, gm) }
    let(:slug) { slug_of(opened["url"]) }

    %i[post patch put delete].each do |verb|
      it "refuses #{verb.to_s.upcase} on the TV route with a valid secret and changes nothing" do
        before_state = link_state(party)
        session = open_session

        session.public_send(verb, tv_path(slug))

        expect(session.response.status).to be_in([ 404, 405, 422 ])
        expect(link_state(party)).to eq(before_state)
      end

      it "refuses #{verb.to_s.upcase} on the TV route with a valid secret when CSRF protection is on" do
        before_state = link_state(party)
        with_forgery_protection do
          session = open_session
          session.public_send(verb, tv_path(slug), params: { authenticity_token: meta_csrf_token(session) })

          expect(session.response.status).to be_in([ 404, 405, 422 ])
        end

        expect(link_state(party)).to eq(before_state)
      end
    end

    it "does not route the management actions under the secret (cut with the secret alone)" do
      before_state = link_state(party)
      session = open_session

      session.delete "#{tv_path(slug)}/revoke"
      session.post "#{tv_path(slug)}/extend"

      expect(link_state(party)).to eq(before_state)
    end
  end
end
