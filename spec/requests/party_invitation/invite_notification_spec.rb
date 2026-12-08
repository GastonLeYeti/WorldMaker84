require "rails_helper"

# Acceptance (ticket "Inviter un joueur par son identifiant lisible"),
# criterion 4: when the invitation is created, the event is broadcast on the
# personal channel of the invitee and on no other; it carries no e-mail address.
RSpec.describe "Inviting a player: real-time notification", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyInvitationHelpers

  let(:party) { create(:party) }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }
  let!(:target) { create(:user) }
  let!(:bystander) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(game_master) unless RSpec.current_example.metadata[:as_stranger] }

  it "broadcasts exactly one event to the invitee on the invitation channel" do
    expect { post_invitation(party, target.readable_id) }
      .to have_broadcasted_to(target).from_channel(PartyInvitationChannel).once
  end

  it "carries the event name and the invitation id, and no e-mail address" do
    expect { post_invitation(party, target.readable_id) }
      .to have_broadcasted_to(target).from_channel(PartyInvitationChannel).with { |payload|
        expect(payload["event"]).to eq("party_invitation_received")
        expect(payload["invitation_id"]).to eq(PartyInvitation.last.id)
        expect(payload.to_json).not_to include(target.email, game_master.email)
      }
  end

  it "broadcasts nothing to the game master, to a player of the table or to an unrelated account" do
    [ game_master, player, bystander ].each do |account|
      expect { post_invitation(party, target.readable_id) }
        .not_to have_broadcasted_to(account).from_channel(PartyInvitationChannel)
      PartyInvitation.delete_all
    end
  end

  it "broadcasts nothing when the invitation is refused (stranger forging the request)", :as_stranger do
    sign_in_through_form(bystander)

    expect { post_invitation(party, target.readable_id) }
      .not_to have_broadcasted_to(target).from_channel(PartyInvitationChannel)
  end
end
