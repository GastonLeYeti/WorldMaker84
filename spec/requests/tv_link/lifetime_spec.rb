require "rails_helper"

# Acceptance (ticket "Lien du mode TV"): 12 h lifetime, signal at 11 h to the
# game master and to the screen, +6 h prolongation, closing of the
# subscriptions at expiry, cut, regeneration. Time is frozen with travel_to and
# the due Active Job jobs are run by hand (see spec/support/tv_link_helpers.rb).
RSpec.describe "TV link lifetime", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include ActionCable::Channel::TestCase::Behavior

  # Resolved lazily so that a missing channel fails the examples, not the load.
  before { self.class.tests TvChannel }

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:gm) { create(:user) }
  let(:start) { Time.zone.local(2026, 10, 10, 9, 0, 0) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
    travel_to(start)
  end

  after do
    restore_queue_adapter
    travel_back
  end

  # Streams of a subscription of the screen (through the link) / of the game master.
  def screen_streams(link)
    stub_connection current_user: nil, tv_link: link
    subscribe(party_id: party.id)
    expect(subscription).to be_confirmed
    subscription.streams
  end

  def gm_streams
    stub_connection current_user: gm, tv_link: nil
    subscribe(party_id: party.id)
    expect(subscription).to be_confirmed
    subscription.streams
  end

  def ending_soon(streams)
    streams.flat_map { |stream| messages_on(stream) }.select { |message| message["event"] == "tv_ending_soon" }
  end

  def session_of_gm
    open_session.tap { |session| login(session, gm) }
  end

  describe "without prolongation" do
    let!(:opened) { open_link(party, gm) }
    let(:link) { TvLink.find_by!(party_id: party.id) }

    it "expires 12 hours after its creation" do
      expect(link.expires_at).to be_within(2.seconds).of(start + 12.hours)
    end

    it "signals nothing before 11 hours" do
      screen = screen_streams(link)
      gm_side = gm_streams
      travel_to(start + 10.hours + 59.minutes)
      run_due_jobs

      expect(ending_soon(screen + gm_side)).to be_empty
    end

    it "signals the end in 1 hour to the game master and to the screen at 11 hours, the invitation to extend going to the game master only" do
      screen = screen_streams(link)
      gm_side = gm_streams
      travel_to(start + 11.hours)
      run_due_jobs

      to_screen = ending_soon(screen)
      to_gm = ending_soon(gm_side)
      expect(to_screen.size).to eq(1)
      expect(to_gm.size).to eq(1)
      expect(to_gm.first["extendable"]).to be(true)
      expect(to_screen.first).not_to have_key("extendable")
      expect(to_screen.first.to_json).not_to match(/extend|prolong|brumes/i)
      expect(screen & gm_side).to be_empty
    end

    it "closes the screen subscriptions at 12 hours and answers the common 404" do
      screen_streams(link)
      travel_to(start + 11.hours)
      run_due_jobs
      travel_to(start + 12.hours)
      run_due_jobs

      expect(disconnected?(link)).to be(true)
      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:not_found)
    end

    it "keeps the link alive between 11 and 12 hours" do
      travel_to(start + 11.hours)
      run_due_jobs
      travel_to(start + 11.hours + 59.minutes)
      run_due_jobs

      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:ok)
      expect(disconnected?(link)).to be(false)
    end
  end

  describe "prolonged by the game master at 11 hours (valid CSRF token)" do
    let!(:opened) { open_link(party, gm) }
    let(:link) { TvLink.find_by!(party_id: party.id) }

    def extend_at_eleven_hours
      travel_to(start + 11.hours)
      run_due_jobs
      with_forgery_protection do
        session = session_of_gm
        response = api(session, :post, "#{link_path(party)}/extend", token: meta_csrf_token(session))
        expect(response).to be_successful, "extend refused: #{response.status}"
      end
    end

    it "moves the deadline to 18 hours after the creation (12 h + 6 h)" do
      extend_at_eleven_hours

      expect(link.reload.expires_at).to be_within(2.seconds).of(start + 18.hours)
    end

    it "keeps the link and the subscriptions alive at 12 hours and at 17 hours" do
      screen_streams(link)
      extend_at_eleven_hours
      travel_to(start + 12.hours)
      run_due_jobs
      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:ok)

      travel_to(start + 16.hours + 59.minutes)
      run_due_jobs
      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:ok)
      expect(disconnected?(link)).to be(false)
    end

    it "signals the end in 1 hour again at 17 hours, to the game master and to the screen" do
      screen = screen_streams(link)
      gm_side = gm_streams
      extend_at_eleven_hours
      travel_to(start + 16.hours + 59.minutes)
      run_due_jobs
      expect(ending_soon(gm_side).size).to eq(1)

      travel_to(start + 17.hours)
      run_due_jobs

      expect(ending_soon(gm_side).size).to eq(2)
      expect(ending_soon(screen).size).to eq(2)
    end

    it "ends the link at 18 hours: 404 and subscriptions closed" do
      screen_streams(link)
      extend_at_eleven_hours
      [ 12.hours, 17.hours, 18.hours ].each do |offset|
        travel_to(start + offset)
        run_due_jobs
      end

      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:not_found)
      expect(disconnected?(link)).to be(true)
    end
  end

  describe "regenerated, then cut, by the game master" do
    let!(:opened) { open_link(party, gm) }
    let(:first_link) { TvLink.find_by!(party_id: party.id) }

    it "makes the first link unknown at once and closes its screen subscription" do
      first = first_link
      screen_streams(first)
      session = session_of_gm
      regenerated = JSON.parse(api(session, :post, "#{link_path(party)}/regenerate").body)

      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:not_found)
      expect(tv_get(slug_of(regenerated["url"]))).to have_http_status(:ok)
      expect(disconnected?(first)).to be(true)
      expect(active_links(party).count).to eq(1)
    end

    it "leaves no active link after the cut, the second link being unknown at once" do
      session = session_of_gm
      regenerated = JSON.parse(api(session, :post, "#{link_path(party)}/regenerate").body)
      second = active_links(party).first
      screen_streams(second)

      api(session, :delete, link_path(party))

      expect(active_links(party)).to be_empty
      expect(tv_get(slug_of(regenerated["url"]))).to have_http_status(:not_found)
      expect(disconnected?(second)).to be(true)
    end

    it "does not let a job scheduled for the old link close or signal the new one" do
      session = session_of_gm
      api(session, :post, "#{link_path(party)}/regenerate")
      fresh = active_links(party).first
      screen = screen_streams(fresh)

      travel_to(start + 12.hours)
      run_due_jobs

      expect(tv_get(slug_of(JSON.parse(api(session, :post, "#{link_path(party)}/regenerate").body)["url"]))).to have_http_status(:ok)
      expect(ending_soon(screen).size).to be <= 1
    end
  end
end
