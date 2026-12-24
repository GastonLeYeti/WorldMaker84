require "rails_helper"

# "Prochaine séance" block of the Partie tab of a player, server side: what the
# page and GET /parties/:party_id/next_session serve. The island itself is
# covered by app/frontend/components/PlanningNextSession.test.jsx.
RSpec.describe "Next session on the player party tab", type: :request do
  include PlanningReadHelpers

  let(:now) { Time.utc(2026, 11, 1, 10) }
  let(:game_master) { create(:user, email: "gm@example.com") }
  let(:player) { create(:user, email: "player@example.com") }
  let!(:party) { party_led_by(game_master, name: "Les Cendres de Valmorne") }
  let!(:membership) { join_as_player(party, player) }
  let(:tab_path) { TabRegistry.find(:party, :player).path_for(party) }
  let(:json_path) { "/parties/#{party.id}/next_session" }

  before { travel_to now }
  after { travel_back }

  def island = Nokogiri::HTML(response.body).at_css('[data-island="next-session"]')
  def props = JSON.parse(island["data-island-props"])

  def answer(session, member, status)
    create(:game_session_attendance, game_session: session, party_membership: member, status: status)
  end

  def statuses(session) = session.fetch("members").to_h { |member| member.values_at("pseudo", "status") }

  it "serves a stranger and a player of another table nothing but the not found answer" do
    session_on(party, starts_at: Time.utc(2026, 11, 14, 18, 30), location: "other", location_details: "Taverne du Port")
    foreign_player = create(:user)
    join_as_player(party_led_by(name: "Autre partie"), foreign_player)

    [ create(:user), foreign_player ].each do |account|
      [ tab_path, json_path ].each do |path|
        reset!
        sign_in_as(account)
        get path

        expect(response).to have_http_status(:not_found)
        [ "2026-11-14", "Taverne du Port", game_master.pseudo, player.pseudo ].each { |text| expect(response.body).not_to include(text) }
      end
    end
  end

  it "sends the anonymous visitor to the sign-in page" do
    get json_path

    expect(response).to redirect_to("/users/sign_in")
  end

  it "shows only the next session of this party, without any e-mail address" do
    session_on(party, starts_at: now - 1.day)
    session_on(party, starts_at: Time.utc(2026, 11, 21, 18, 30))
    upcoming = session_on(party, starts_at: Time.utc(2026, 11, 14, 18, 30))
    other = party_led_by(name: "La Marche des Neuf Portes")
    join_as_player(other, player)
    session_on(other, starts_at: Time.utc(2026, 11, 7, 18, 30))
    sign_in_as(player)
    get tab_path

    expect(props.fetch("session")).to include("id" => upcoming.id, "starts_at" => "2026-11-14T18:30:00Z")
    expect(props.fetch("gameMaster")).to eq(game_master.pseudo)
    [ "2026-11-07", "2026-11-21", "2026-10-31" ].each { |day| expect(response.body).not_to include(day) }
    expect(response.body).not_to include("La Marche des Neuf Portes")
    expect(response.body).not_to match(/[\w.+-]+@example\.com/)
  end

  it "serves the answers of the whole table, game master included, and counts one present" do
    present, absent = Array.new(2) { join_as_player(party) }
    session = session_on(party, starts_at: Time.utc(2026, 11, 14, 18, 30))
    { party.party_memberships.gm.first => "absent", present => "present", absent => "absent" }.each { |member, status| answer(session, member, status) }
    sign_in_as(player)
    get json_path

    served = response.parsed_body.fetch("session")
    expect(statuses(served)).to eq(game_master.pseudo => "absent", present.user.pseudo => "present",
                                   absent.user.pseudo => "absent", player.pseudo => nil)
    expect(served.fetch("counts")).to eq("present" => 1, "maybe" => 0, "absent" => 2, "no_response" => 1)
    expect(served.fetch("own_status")).to be_nil
  end

  it "has no session to serve when there is none, or only past ones" do
    sign_in_as(player)
    get tab_path
    expect(props.fetch("session")).to be_nil

    session_on(party, starts_at: now - 1.hour)
    get json_path
    expect(response.parsed_body).to eq("session" => nil)
  end

  it "takes its texts from config/locales/fr.yml, offers nothing about cancelling, and links to the planning" do
    session_on(party, starts_at: Time.utc(2026, 11, 14, 18, 30))
    sign_in_as(player)
    get tab_path

    texts = I18n.t("plannings.show.labels").merge(I18n.t("player_party_tabs.show.next_session.labels"))
    expect(props.fetch("labels")).to eq(texts.deep_stringify_keys)
    expect(props.fetch("labels")).to include("answer_present" => "Je serai là", "answer_maybe" => "Peut-être", "answer_absent" => "Absent")
    expect(response.body).not_to match(/annul/i)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css("h2#party-tab-next-session-title").text).to eq("Prochaine séance")
    expect(document.css("main a[href='/planning']").map(&:text)).to eq([ "Tout mon planning" ])
  end
end
