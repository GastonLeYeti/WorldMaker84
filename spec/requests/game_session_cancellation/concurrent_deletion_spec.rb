require "rails_helper"

# A session deleted twice at the same moment is cancelled once: only the request
# that really deletes it queues the e-mails.
RSpec.describe "Session cancelled twice: cancellation e-mail", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let!(:upcoming) { new_session(party, gm) }

  it "queues nothing for a second copy of an already deleted session" do
    first = GameSession.find(upcoming.id)
    second = GameSession.find(upcoming.id)
    GameSessionPlanning.remove(game_session: first)

    expect { GameSessionPlanning.remove(game_session: second) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(mail_jobs.size).to eq(2)
  end

  it "queues nothing when the surrounding transaction is rolled back" do
    ActiveRecord::Base.transaction(requires_new: true) do
      GameSessionPlanning.remove(game_session: upcoming)
      raise ActiveRecord::Rollback
    end

    expect(mail_jobs).to be_empty
    expect(GameSession.exists?(upcoming.id)).to be(true)
  end

  it "answers 404 to the request whose session is deleted after being loaded" do
    allow(GameSessionPlanning).to receive(:remove).and_wrap_original do |remove, **arguments|
      GameSession.where(id: upcoming.id).delete_all
      remove.call(**arguments)
    end
    login(gm)

    with_forgery_protection { send_json(:delete, member_path(upcoming)) }

    expect(response).to have_http_status(:not_found)
    expect(mail_jobs).to be_empty
  end
end
