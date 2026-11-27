require "rails_helper"

# Acceptance (ticket "Inviter un joueur par son identifiant lisible"),
# criteria 2 and 3: unknown identifier, existing member, the game master himself
# and a duplicate are form errors that create nothing; a successful invitation
# answers with the pseudo and readable identifier of the invitee only (through
# PublicAccountProjection), never the e-mail address.
RSpec.describe "Inviting a player: behaviour", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyInvitationHelpers

  let(:party) { create(:party) }
  let!(:game_master) { gm_of(party) }
  let!(:target) { create(:user, pseudo: "Aria") }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(game_master) }

  def expect_form_error(key)
    state = invitations_state
    yield
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include(message(key))
    expect(invitations_state).to eq(state)
  end

  describe "refusals (criterion 2)" do
    it "shows a form error for a readable identifier that does not exist, and creates nothing" do
      expect_form_error(:unknown_readable_id) { post_invitation(party, "#ZZZ-0000") }
    end

    it "shows a form error for an empty readable identifier, and creates nothing" do
      state = invitations_state
      post_invitation(party, "")

      expect(response).to have_http_status(:unprocessable_content)
      expect(invitations_state).to eq(state)
    end

    it "shows a form error for an account that already is a member of the party, and creates nothing" do
      member = player_of(party)

      expect_form_error(:already_member) { post_invitation(party, member.readable_id) }
    end

    it "shows a form error for the game master's own identifier, and creates nothing" do
      expect_form_error(:self_invitation) { post_invitation(party, game_master.readable_id) }
    end

    it "does not tell apart an account of another table from any other existing account" do
      other_player = player_of(create(:party))
      post_invitation(party, other_player.readable_id)

      expect(response).to have_http_status(:created)
    end
  end

  describe "success and duplicate (criterion 3)" do
    it "answers with the pseudo and the readable identifier of the invitee, exactly the PublicAccountProjection" do
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body.fetch("invitation").except("id")).to eq(PublicAccountProjection.call(target).stringify_keys)
    end

    it "never exposes the e-mail address of the invitee (nor of anyone else) in the response" do
      post_invitation(party, target.readable_id)

      expect(response.body).not_to include(target.email)
      expect(response.body).not_to include(game_master.email)
      expect(response.body).not_to include("email")
    end

    it "does not create a duplicate on a second send for the same account" do
      post_invitation(party, target.readable_id)
      state = invitations_state
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(message(:already_invited))
      expect(invitations_state).to eq(state)
      expect(PartyInvitation.where(party: party, invited_user: target).count).to eq(1)
    end

    it "does not broadcast anything on a refused invitation" do
      expect { post_invitation(party, "#ZZZ-0000") }.not_to have_broadcasted_to(target).from_channel(PartyInvitationChannel)
    end

    it "does not show the invitee's e-mail address on the HTML page after an HTML submission" do
      post invitations_path(party), params: { party_invitation: { readable_id: target.readable_id } },
                                    headers: { "X-CSRF-Token" => page_csrf_token }
      follow_redirect! if response.redirect?

      expect(response.body).not_to include(target.email)
    end
  end
end
