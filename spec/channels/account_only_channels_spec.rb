require "rails_helper"

# Regression: a TV connection (no account, valid link) must never be accepted
# by a channel other than TvChannel, whatever the channel (future ones included).
RSpec.describe "Channels reserved to accounts", type: :request do
  include ActionCable::Channel::TestCase::Behavior

  let(:party) { create(:party) }
  let(:link) do
    TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 12.hours.from_now)
  end

  def account_channels
    Rails.application.eager_load!
    ApplicationCable::Channel.descendants.reject { |klass| klass.name.nil? } - [ TvChannel ]
  end

  it "covers the existing account channels" do
    expect(account_channels).to include(DemoChannel, PartyGenerationChannel)
  end

  it "rejects a TV connection on every channel other than TvChannel" do
    account_channels.each do |channel_class|
      self.class.tests channel_class
      stub_connection current_user: nil, tv_link: link
      subscribe party_id: party.id

      expect(subscription).to be_rejected, "#{channel_class} accepted a TV connection"
      expect(subscription.streams).to be_empty, "#{channel_class} opened a stream for a TV connection"
    end
  end

  # The account is the game master of the party, so that a channel reserved to
  # the members of a party (subscribed with its id) accepts it too.
  it "still accepts an account on those channels" do
    user = create(:user)
    create(:party_membership, :game_master, party: party, user: user)
    account_channels.each do |channel_class|
      self.class.tests channel_class
      stub_connection current_user: user, tv_link: nil
      subscribe party_id: party.id

      expect(subscription).to be_confirmed, "#{channel_class} refused an account"
    end
  end
end
