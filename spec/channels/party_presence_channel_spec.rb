require "rails_helper"

# Acceptance: server-side presence of the members of a party and of its TV
# screen. Contract at the top of spec/support/party_presence_helpers.rb.
RSpec.describe "Presence of a party on its channels", :party_channel, :party_presence, type: :channel do
  include ActiveSupport::Testing::TimeHelpers

  before do
    self.class.tests PartyChannel
    travel_to Time.utc(2026, 12, 14, 20, 0, 0)
  end

  after { travel_back }

  let!(:table) { presence_table }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:alice) { table[2] }
  let(:bob) { table[3] }

  describe "criterion 1: online while at least one subscription is open, whatever the number of tabs" do
    it "a player is offline before subscribing and online once subscribed" do
      open_tab(gm, party)
      expect(member_named(initial_states.last, alice)).to be_nil.or include("online" => false)

      open_tab(alice, party)

      expect(member_named(presence_events(party, :table).last, alice)).to include("online" => true)
    end

    it "stays online while one of two tabs is still open, goes offline when the last one closes" do
      open_tab(gm, party)
      first = open_tab(alice, party)
      second = open_tab(alice, party)

      close_tab(first)
      expect(presence_events(party, :table).last).to include("members" => include(a_hash_including("pseudo" => alice.pseudo, "online" => true)))

      close_tab(second)
      expect(member_named(presence_events(party, :table).last, alice)).to include("online" => false)
    end

    it "does not broadcast anything when a second tab opens or when a tab closes while another stays" do
      open_tab(alice, party)
      first = open_tab(alice, party)
      count = presence_events(party, :table).size

      second = open_tab(alice, party)
      close_tab(second)

      expect(presence_events(party, :table).size).to eq(count)
      expect(first).to be_present
    end

    it "the game master is a member of the list, role gm, online once subscribed" do
      open_tab(gm, party)

      expect(member_named(presence_events(party, :gm).last, gm)).to include("role" => "gm", "online" => true)
    end

    it "lists the game master first, then the players by joining order, no pending invitation" do
      create(:party_invitation, party: party, creator: gm, invited_user: create(:user))
      open_tab(gm, party)

      expect(presence_events(party, :gm).last["members"].map { |m| m["pseudo"] }).to eq([ gm, alice, bob ].map(&:pseudo))
    end
  end

  describe "criterion 1: a phantom subscription expires (TTL, with travel_to)" do
    it "a subscription never closed (process crash) stops counting after the TTL, read by a new subscriber" do
      open_tab(alice, party)
      travel PartyPresence::TTL + 1.second

      open_tab(gm, party)

      expect(member_named(initial_states.last, alice)).to include("online" => false)
    end

    it "the reaper broadcasts the change to both streams when the phantom expires" do
      open_tab(alice, party)
      travel PartyPresence::TTL + 1.second

      PresenceReaperJob.perform_now

      expect(member_named(presence_events(party, :table).last, alice)).to include("online" => false)
      expect(member_named(presence_events(party, :gm).last, alice)).to include("online" => false)
    end

    it "the reaper broadcasts nothing when nothing changed" do
      open_tab(alice, party)
      count = presence_events(party, :table).size

      PresenceReaperJob.perform_now

      expect(presence_events(party, :table).size).to eq(count)
    end

    it "a subscription kept alive by its timers stays online well beyond the TTL" do
      tab = open_tab(alice, party)
      4.times do
        travel PartyPresence::TOUCH_EVERY
        tick(tab)
      end
      PresenceReaperJob.perform_now
      open_tab(gm, party)

      expect(member_named(initial_states.last, alice)).to include("online" => true)
    end

    it "the channel refreshes its row at least twice per TTL, with a server-side timer only" do
      expect(PartyChannel.periodic_timers.map { |_, options| options[:every] }.min).to be <= PartyPresence::TTL / 2
      expect(PartyChannel.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end

    it "the reaper is scheduled every minute in production" do
      recurring = YAML.safe_load_file(Rails.root.join("config/recurring.yml"), aliases: true)
      expect(recurring.fetch("production").values.map { |task| task["class"] }).to include("PresenceReaperJob")
    end
  end

  describe "criterion 2: the event is allow-listed and sized to its audience" do
    before do
      alice.update!(dice_color: "violet", dice_finish: "nacre")
      open_tab(alice, party)
    end

    it "the table message holds members only, never tv_connected, e-mail or account id" do
      message = presence_events(party, :table).last
      raw = broadcasts(PartyChannel.stream_name(party.id, :table)).join

      expect(message.keys.sort).to eq(%w[event members])
      expect(message["members"]).to all(satisfy { |m| m.keys.sort == PartyPresenceHelpers::MEMBER_KEYS.sort })
      expect(member_named(message, alice)).to include("role" => "player", "dice_style" => { "color" => "violet", "finish" => "nacre" })
      expect(raw).not_to include("tv_connected")
      [ alice, gm, bob ].each { |u| expect(raw).not_to include(u.email) }
      expect(raw).not_to match(/"(id|user_id|email)"/)
    end

    it "the game master message holds the same members plus tv_connected, still no e-mail or id" do
      message = presence_events(party, :gm).last
      raw = broadcasts(PartyChannel.stream_name(party.id, :gm)).join

      expect(message.keys.sort).to eq(%w[event members tv_connected])
      expect(message["tv_connected"]).to be(false)
      expect(message["members"]).to eq(presence_events(party, :table).last["members"])
      [ alice, gm, bob ].each { |u| expect(raw).not_to include(u.email) }
      expect(raw).not_to match(/"(id|user_id|email)"/)
    end
  end

  describe "criterion 1 and 2: the TV is connected while at least one valid screen subscription exists" do
    it "connects on the first screen, disconnects when the last one closes, game master stream only" do
      first = open_screen(party)
      second = open_screen(party)
      expect(presence_events(party, :gm).last["tv_connected"]).to be(true)

      with_channel(TvChannel) { close_tab(first) }
      expect(presence_events(party, :gm).last["tv_connected"]).to be(true)

      with_channel(TvChannel) { close_tab(second) }
      expect(presence_events(party, :gm).last["tv_connected"]).to be(false)
      expect(broadcasts(PartyChannel.stream_name(party.id, :table)).join).not_to include("tv_connected")
    end

    it "a screen that never closes expires after the TTL" do
      open_screen(party)
      travel PartyPresence::TTL + 1.second

      PresenceReaperJob.perform_now

      expect(presence_events(party, :gm).last["tv_connected"]).to be(false)
    end

    it "the game master subscribing to the TV channel does not make the TV connected" do
      with_channel(TvChannel) do
        stub_connection current_user: gm, tv_link: nil
        subscribe(party_id: party.id)
      end

      expect(presence_events(party, :gm).select { |m| m["tv_connected"] }).to be_empty
    end

    it "a rejected screen (revoked link) does not make the TV connected" do
      link = TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 12.hours.from_now)
      link.update_columns(revoked_at: Time.current)
      with_channel(TvChannel) do
        stub_connection current_user: nil, tv_link: link
        subscribe(party_id: party.id)
        expect(subscription).to be_rejected
      end

      expect(presence_events(party, :gm).select { |m| m["tv_connected"] }).to be_empty
    end

    it "the TV channel refreshes its row with a server-side timer too" do
      expect(TvChannel.periodic_timers.map { |_, options| options[:every] }.min).to be <= PartyPresence::TTL / 2
    end
  end

  describe "criterion 3: the initial state carries the current presence through the audience of the subscriber" do
    before do
      open_tab(alice, party)
      open_screen(party)
    end

    it "gives a player the members (himself online), without tv_connected" do
      open_tab(bob, party)
      presence = initial_states.last["presence"]

      expect(presence.keys).to eq([ "members" ])
      expect(member_named(initial_states.last, alice)).to include("online" => true)
      expect(member_named(initial_states.last, bob)).to include("online" => true)
      expect(member_named(initial_states.last, gm)).to include("online" => false)
      expect(initial_states.last.to_json).not_to include("tv_connected")
    end

    it "gives the game master the members plus tv_connected" do
      open_tab(gm, party)
      presence = initial_states.last["presence"]

      expect(presence.keys.sort).to eq(%w[members tv_connected])
      expect(presence["tv_connected"]).to be(true)
      expect(presence["members"].flat_map(&:keys).uniq.sort).to eq(PartyPresenceHelpers::MEMBER_KEYS.sort)
    end
  end

  describe "criterion 4: no leak outside the table" do
    let!(:other) { presence_table }

    it "a stranger cannot subscribe, receives nothing and changes nothing" do
      stranger = create(:user)
      count = presence_events(party, :gm).size

      stub_connection current_user: stranger, tv_link: nil
      subscribe(party_id: party.id)

      expect(subscription).to be_rejected
      expect(transmissions).to be_empty
      expect(presence_events(party, :gm).size).to eq(count)
      open_tab(gm, party)
      expect(member_named(initial_states.last, stranger)).to be_nil
    end

    it "a member of another party gets no presence of this party" do
      stub_connection current_user: other[2], tv_link: nil
      subscribe(party_id: party.id)

      expect(subscription).to be_rejected
      expect(transmissions).to be_empty
    end

    it "the presence of a party never reaches the streams of another one" do
      open_tab(alice, party)
      open_screen(party)

      [ :gm, :table ].each { |audience| expect(presence_events(other[0], audience)).to be_empty }
      open_tab(other[1], other[0])
      expect(initial_states.last.to_json).not_to include(alice.pseudo)
      expect(initial_states.last.dig("presence", "tv_connected")).to be(false)
    end
  end
end
