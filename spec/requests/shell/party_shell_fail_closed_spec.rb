require "rails_helper"

# Acceptance (ticket "Implémenter le rail de marque-pages (TabRail) et le shell
# à onglets", security review feedback): the shell authorizes a page by
# the roles of its registry entry. A page that does not declare its entry
# (`shell_tab`) must be refused to every role (fail-closed), never served: a
# forgotten declaration must not open a page, GM-only pages included.
#
# The assertion is "never 200 with the page content": an error raised or a
# refusal status (403/404) are both acceptable, the implementation chooses.
RSpec.describe "Party shell, page without a declared tab", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include ShellHelpers

  let(:party_p) { create_party("Table Fermee P") }
  let(:gm_p) { create_account.tap { |account| join(party_p, account, gm_role) } }
  let(:player_p) { create_account.tap { |account| join(party_p, account, player_role) } }
  let(:stranger) { create_account }

  around do |example|
    snapshot = TabRegistry.snapshot
    example.run
  ensure
    TabRegistry.restore(snapshot) if snapshot
  end

  before do
    registered_probe_tabs
    define_probe_pages
    [ gm_p, player_p, stranger ]
  end

  after { Rails.application.reload_routes! }

  def sign_in(account) = sign_in_via_form(email: account.email)

  # Routes for a page that forgot `shell_tab` and for a declared open page.
  def define_probe_pages
    stub_const("ShellUndeclaredController", Class.new(PartyShellController) do
      def show = render(html: "PROBE-UNDECLARED-CONTENT".html_safe, layout: true)
    end)
    stub_const("ShellDeclaredController", Class.new(PartyShellController) do
      shell_tab :probe_open

      def show = render(html: "PROBE-DECLARED-CONTENT".html_safe, layout: true)
    end)
    stub_const("ShellDeclaredGmController", Class.new(PartyShellController) do
      shell_tab :probe_gm_only

      def show = render(html: "PROBE-DECLARED-GM-CONTENT".html_safe, layout: true)
    end)
    Rails.application.routes.draw do
      devise_for :users
      get "up" => "rails/health#show"
      scope "/parties/:party_id" do
        get "probe_undeclared", to: "shell_undeclared#show"
        get "probe_declared", to: "shell_declared#show"
        get "probe_declared_gm", to: "shell_declared_gm#show"
      end
    end
  end

  # Outcome of a request: [status, body]; a raised error counts as a refusal
  # (status 500, empty body), so that only a served page can fail the specs.
  def outcome(path)
    get path
    [ response.status, response.body ]
  rescue StandardError
    [ 500, "" ]
  end

  describe "a page of a controller inheriting PartyShellController without shell_tab" do
    {
      "the game master" => :gm_p,
      "a player" => :player_p,
      "a connected stranger to the party" => :stranger
    }.each do |label, account_name|
      it "is never served (never 200, no page content) to #{label}" do
        sign_in(send(account_name))

        status, body = outcome("/parties/#{party_p.id}/probe_undeclared")

        expect(status).not_to eq(200)
        expect(body).not_to include("PROBE-UNDECLARED-CONTENT")
      end
    end
  end

  describe "a page that declares its tab keeps working according to the role" do
    it "serves the declared open page to a player" do
      sign_in(player_p)

      get "/parties/#{party_p.id}/probe_declared"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("PROBE-DECLARED-CONTENT")
    end

    it "serves the declared GM-only page to the game master" do
      sign_in(gm_p)

      get "/parties/#{party_p.id}/probe_declared_gm"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("PROBE-DECLARED-GM-CONTENT")
    end

    it "refuses the declared GM-only page to a player" do
      sign_in(player_p)

      get "/parties/#{party_p.id}/probe_declared_gm"

      expect(response.status).to be_in([ 403, 404 ])
      expect(response.body).not_to include("PROBE-DECLARED-GM-CONTENT")
    end

    it "gives 404 on a declared page to a stranger" do
      sign_in(stranger)

      get "/parties/#{party_p.id}/probe_declared"

      expect(response).to have_http_status(:not_found)
    end
  end
end
