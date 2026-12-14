require "rails_helper"

# Acceptance: the server-rendered party page shows the presence stack in the
# party bar; "TV connectée" is for the game master only (decision 32).
RSpec.describe "Presence in the party bar", :party_presence, type: :request do
  include AccountsHelpers

  let!(:table) { presence_table }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:alice) { table[2] }
  let(:bob) { table[3] }
  let(:stranger) { create(:user) }

  def sign_in(user) = sign_in_via_form(email: user.email)

  def bar = Nokogiri::HTML(response.body).at_css("[data-party-bar]")

  def connect_alice_and_tv
    ChannelPresence.create!(party_id: party.id, user_id: alice.id, kind: "party", connection_key: "tab-1", expires_at: 1.minute.from_now)
    ChannelPresence.create!(party_id: party.id, user_id: nil, kind: "tv", connection_key: "screen-1", expires_at: 1.minute.from_now)
  end

  before { connect_alice_and_tv }

  it "shows the stack of the members in the party bar for a player, online and offline written" do
    sign_in(alice)
    get "/parties/#{party.id}/carte"

    stack = bar.at_css(".ds-presence")
    expect(stack).not_to be_nil
    expect(stack.css(".ds-presence__item--online").map(&:text).join).to include("#{alice.pseudo}, connecté")
    expect(stack.css(".ds-presence__item--offline").map(&:text).join).to include("#{bob.pseudo}, hors ligne")
  end

  it "shows TV connectée to the game master only" do
    sign_in(gm)
    get "/parties/#{party.id}/carte"
    expect(bar.text).to include("TV connectée")
  end

  it "never shows TV connectée nor tv_connected to a player" do
    sign_in(alice)
    get "/parties/#{party.id}/carte"
    expect(response.body).not_to include("TV connectée")
    expect(response.body).not_to include("tv_connected")
  end

  it "never prints an e-mail address in the bar or in the island props" do
    sign_in(alice)
    get "/parties/#{party.id}/carte"

    [ gm, alice, bob ].each { |u| expect(response.body).not_to include(u.email) }
  end

  it "mounts the live presence island in the bar, with the party and the role" do
    sign_in(gm)
    get "/parties/#{party.id}/carte"

    node = bar.at_css("[data-island='presence']")
    expect(node).not_to be_nil
    props = JSON.parse(node["data-island-props"])
    expect(props).to include("partyId" => party.id, "role" => "gm")
  end

  it "gives a stranger a 404 with no pseudo of the table" do
    sign_in(stranger)
    get "/parties/#{party.id}/carte"

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(alice.pseudo)
  end

  it "gives an anonymous visitor no page" do
    get "/parties/#{party.id}/carte"

    expect(response).not_to have_http_status(:ok)
    expect(response.body).not_to include(alice.pseudo)
  end
end
