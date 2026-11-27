require "rails_helper"

# Acceptance (ticket "Configurer Action Cable + squelette Vite/React"):
# the demonstration channel is receive-only. The channel class name is left to
# the developer: the spec discovers the single subclass of ApplicationCable::Channel.
RSpec.describe "Demonstration channel", type: :channel do
  include AccountsHelpers
  include CableHelpers

  let(:channel_class) { demo_channel_class }
  let(:user) { create_user }

  # The channel class is discovered, not named: bind the test case to it.
  before { self.class.tests channel_class }

  def subscribe_as(user)
    stub_connection current_user: user
    subscribe
  end

  def stream_name
    subscription.streams.first
  end

  describe "subscription" do
    it "is confirmed for an authenticated user and streams from a named stream" do
      subscribe_as(user)

      expect(subscription).to be_confirmed
      expect(subscription.streams).not_to be_empty
    end

    it "carries a message broadcast by the server to its stream" do
      subscribe_as(user)
      stream = stream_name

      expect { ActionCable.server.broadcast(stream, { hello: "table" }) }
        .to have_broadcasted_to(stream).with(hello: "table")
    end
  end

  describe "receive-only (no mutation over the WebSocket)" do
    it "defines no action method besides subscribed and unsubscribed" do
      actions = channel_class.action_methods.to_a - %w[subscribed unsubscribed]

      expect(actions).to be_empty
    end

    it "defines no public instance method besides subscribed and unsubscribed" do
      public_methods = channel_class.public_instance_methods(false).map(&:to_s) - %w[subscribed unsubscribed]

      expect(public_methods).to be_empty
    end

    %w[speak ping move_token roll_dice receive appear].each do |action|
      it "ignores a forged perform of '#{action}' and broadcasts nothing" do
          subscribe_as(user)
        stream = stream_name
        before_count = ActionCable.server.pubsub.broadcasts(stream).size

        perform action.to_sym, { message: "forged" }

        expect(ActionCable.server.pubsub.broadcasts(stream).size).to eq(before_count)
      end
    end
  end

  it "is not the only way in: every channel of the application is receive-only" do
    offenders = application_channel_classes.select do |klass|
      (klass.action_methods.to_a - %w[subscribed unsubscribed]).any?
    end

    expect(offenders.map(&:name)).to be_empty
  end
end
