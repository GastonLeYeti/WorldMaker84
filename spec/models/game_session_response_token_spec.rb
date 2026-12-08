require "rails_helper"

RSpec.describe GameSessionResponseToken do
  include ActiveSupport::Testing::TimeHelpers

  let(:game_session) { create(:game_session, starts_at: Time.utc(2026, 11, 7, 18, 0)) }
  let(:member) { create(:party_membership, :player, party: game_session.party) }

  before { travel_to Time.utc(2026, 10, 20, 12, 0) }
  after { travel_back }

  def issue(status = "present", membership = member)
    described_class.issue(game_session: game_session, party_membership: membership, status: status)
  end

  describe ".issue" do
    it "stores the digest of the secret only, and expires at the start of the session" do
      secret = issue
      link = described_class.last

      expect(link.token_digest).to eq(described_class.digest_of(secret))
      expect(described_class.where(token_digest: secret)).to be_empty
      expect(link.expires_at).to eq(game_session.starts_at)
    end

    it "refuses a member of another party" do
      stranger = create(:party_membership, :player)

      expect { issue("present", stranger) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "refuses a session that has already started" do
      travel_to game_session.starts_at

      expect { issue }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  describe ".find_usable" do
    it "never queries the database for a malformed secret" do
      [ nil, "", "short", 42, [ "x" * 43 ], "#{'a' * 42}!" ].each do |secret|
        expect(described_class.find_usable(secret)).to be_nil
      end
    end

    it "refuses a link whose session was moved earlier than its expiry" do
      secret = issue
      game_session.update_columns(starts_at: Time.current - 1.minute)

      expect(described_class.find_usable(secret)).to be_nil
    end
  end

  describe ".redeem" do
    it "records the answer once and consumes the link" do
      secret = issue("absent")

      expect(described_class.redeem(secret)).to eq("absent")
      expect(described_class.redeem(secret)).to be_nil
      expect(game_session.response_status_of(member)).to eq("absent")
      expect(described_class.last.consumed_at).to eq(Time.current)
    end

    it "records nothing when another request claimed the link first" do
      secret = issue
      link = described_class.find_usable(secret)
      described_class.where(id: link.id).update_all(consumed_at: Time.current)
      allow(described_class).to receive(:find_usable).and_return(link)

      expect(described_class.redeem(secret)).to be_nil
      expect(GameSessionAttendance.count).to eq(0)
    end
  end

  it "goes away with its session and with its membership" do
    issue
    member.destroy!
    issue("present", create(:party_membership, :player, party: game_session.party))
    game_session.destroy!

    expect(described_class.count).to eq(0)
  end
end
