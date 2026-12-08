require "rails_helper"

# Acceptance (ticket "Implémenter le rail de marque-pages (TabRail) et le shell
# à onglets"): the shell loads the party through the scoped mechanism, shows the
# tabs of the contextual role (read from PartyMembership), and refuses a
# GM-only page to a player on the server. Test pages and the contract: see
# spec/support/shell_helpers.rb.
RSpec.describe "Party shell", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include ShellHelpers

  let(:party_p) { create_party("Table Secrète P") }
  let(:party_q) { create_party("Table Q") }
  let(:gm_p) { create_account.tap { |account| join(party_p, account, gm_role) } }
  let(:player_p) { create_account.tap { |account| join(party_p, account, player_role) } }
  let(:stranger) { create_account }
  # The same account: player of P, game master of Q.
  let(:both) { create_account.tap { |account| join(party_p, account, player_role) && join(party_q, account, gm_role) } }

  around do |example|
    snapshot = TabRegistry.snapshot
    example.run
  ensure
    TabRegistry.restore(snapshot) if snapshot
  end

  before do
    registered_probe_tabs
    define_shell_probe_pages
    [ gm_p, player_p, stranger, both ]
  end

  after { Rails.application.reload_routes! }

  def sign_in(account) = sign_in_via_form(email: account.email)

  describe "a connected account that is neither game master nor player of P (forged identifier)" do
    before { sign_in(stranger) }

    %w[probe_open probe_gm_only].each do |page|
      it "gets 404 on /parties/P/#{page}, with no tab and no name of P" do
        get "/parties/#{party_p.id}/#{page}"

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(party_p.name)
        expect(response.body).not_to include("Probe")
        expect(response.body).not_to include("data-tab-rail")
      end
    end

    it "gets the very same 404 as for a party that does not exist" do
      get "/parties/#{party_p.id}/probe_open"
      foreign = [ response.status, response.body ]

      get "/parties/987654321/probe_open"

      expect([ response.status, response.body ]).to eq(foreign)
    end
  end

  describe "a visitor who is not signed in" do
    it "is sent to the sign-in page, whatever the page of P" do
      %w[probe_open probe_gm_only].each do |page|
        get "/parties/#{party_p.id}/#{page}"

        expect(response).to redirect_to("/users/sign_in")
        expect(response.body).not_to include(party_p.name)
      end
    end
  end

  describe "a player (not game master) of P" do
    before { sign_in(player_p) }

    it "is refused the GM-only page on the server, with a forged URL, and sees none of its content" do
      get "/parties/#{party_p.id}/probe_gm_only"

      expect(response.status).to be_in([ 403, 404 ])
      expect(response.body).not_to include("PROBE-GM-ONLY-CONTENT")
      expect(response.body).not_to include("Probe GM only")
    end

    it "is served the page open to all members inside the shell" do
      get "/parties/#{party_p.id}/probe_open"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("PROBE-OPEN-CONTENT")
      expect(rail_for("player")).not_to be_nil
    end

    it "gets a rail with no tab reserved to the game master (Fiches, PNJ, Armes, Univers, or a GM-only test tab)" do
      get "/parties/#{party_p.id}/probe_open"
      keys = tab_nodes(rail_for("player")).map { |tab| tab["data-tab-key"] }

      expect(keys & ShellHelpers::GM_ONLY_KEYS).to be_empty
      expect(keys).to include("probe_open")
    end
  end

  describe "the same account, player of P and game master of Q (the role is the table's, not the account's)" do
    before { sign_in(both) }

    it "has no GM tab on P" do
      get "/parties/#{party_p.id}/probe_open"

      expect(tab_nodes(rail_for("player")).map { |tab| tab["data-tab-key"] }).not_to include("probe_gm_only")
    end

    it "sees the GM tab on Q, pointing at Q's page, and can open it" do
      get "/parties/#{party_q.id}/probe_open"
      rail = rail_for("gm")

      expect(tab_node(rail, "probe_gm_only")["href"]).to eq("/parties/#{party_q.id}/probe_gm_only")
      get "/parties/#{party_q.id}/probe_gm_only"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("PROBE-GM-ONLY-CONTENT")
    end
  end

  describe "the rail of a real party lists the delivered pages only" do
    before { sign_in(gm_p) }

    it "shows the entry with a page and no link for the entry whose page is not delivered" do
      get "/parties/#{party_p.id}/probe_open"
      keys = tab_nodes(rail_for("gm")).map { |tab| tab["data-tab-key"] }

      expect(keys).to include("probe_open", "probe_gm_only")
      expect(keys).not_to include("probe_unshipped")
      expect(response.body).not_to include("Probe unshipped")
    end

    it "points every tab at a real page: no empty href, no #" do
      get "/parties/#{party_p.id}/probe_open"

      hrefs = tab_nodes(rail_for("gm")).map { |tab| tab["href"] }.compact
      expect(hrefs).not_to be_empty
      expect(hrefs).to all(satisfy { |href| href.present? && href != "#" })
    end

    it "marks the page being viewed as the current tab, and only that one" do
      get "/parties/#{party_p.id}/probe_gm_only"
      current = tab_nodes(rail_for("gm")).select { |tab| tab["aria-current"] == "page" }

      expect(current.map { |tab| tab["data-tab-key"] }).to eq([ "probe_gm_only" ])
    end
  end

  describe "the shell persists across tab changes" do
    before { sign_in(gm_p) }

    it "wraps the content of the tab in one turbo-frame and keeps the rail outside of it, its tabs targeting the frame" do
      get "/parties/#{party_p.id}/probe_open"
      frames = doc.css("turbo-frame")

      expect(frames.size).to eq(1)
      expect(frames.first.text).to include("PROBE-OPEN-CONTENT")
      expect(frames.first.css("[data-tab-rail]")).to be_empty
      expect(rail_for("gm").ancestors.none? { |node| node.name == "turbo-frame" }).to be(true)
      tab_nodes(rail_for("gm")).select { |tab| tab["href"] }.each do |tab|
        expect(tab["data-turbo-frame"]).to eq(frames.first["id"])
      end
    end

    it "has a combat entry of the shell that is false by default" do
      expect(PartyShellController.new.send(:combat_mode?)).to be(false)
    end
  end
end
