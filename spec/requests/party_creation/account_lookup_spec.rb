require "rails_helper"

# Acceptance (ticket "Liste d'invités préparée"), criterion 5: the existence
# check of a readable identifier for the step « Joueurs ». The contract is
# described at the top of spec/support/prepared_invitees_helpers.rb.
RSpec.describe "Existence check of a readable identifier", type: :request do
  include AccountsHelpers
  include PartyCreationHelpers
  include PreparedInviteesHelpers

  let(:searcher) { create(:user) }
  let!(:target) { account_with_readable_id("#ABC-1234", pseudo: "Brune") }

  def lookup(readable_id)
    get account_lookup_path, params: { readable_id: readable_id }, headers: PreparedInviteesHelpers::JSON_HEADERS
  end

  it "refuses an anonymous visitor (401) without revealing the account" do
    lookup(target.readable_id)

    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include("Brune")
  end

  it "answers a signed-in account with the pseudo and the readable identifier only, never the e-mail" do
    sign_in_through_form(searcher)

    lookup("#ABC-1234")

    expect(response).to have_http_status(:ok)
    expect(json_body).to eq("account" => { "pseudo" => "Brune", "readable_id" => "#ABC-1234" })
    expect(response.body).not_to include(target.email)
  end

  it "answers « introuvable » (404) for an unknown identifier" do
    sign_in_through_form(searcher)

    lookup("#ZZZ-0000")

    expect(response).to have_http_status(:not_found)
    expect(json_body).to eq("error" => I18n.t("account_lookup.errors.not_found", locale: :fr))
    expect(I18n.exists?("account_lookup.errors.not_found", :fr)).to be(true)
  end

  it "answers a deleted account exactly like an unknown one" do
    sign_in_through_form(searcher)
    delete_account!(target)

    lookup("#ABC-1234")
    deleted = [ response.status, response.body ]
    lookup("#ZZZ-0000")

    expect(deleted.first).to eq(404)
    expect([ response.status, response.body ]).to eq(deleted)
  end

  it "answers 429 beyond the rate limit, while the first calls are served" do
    sign_in_through_form(searcher)
    target

    statuses = Array.new(60) { lookup("#ABC-1234").then { response.status } }

    expect(statuses.first).to eq(200)
    expect(statuses).to include(429)
    expect(statuses.drop_while { |status| status != 429 }.uniq).to eq([ 429 ])
  end

  it "never reads the identifier as anything but a string (no array, no hash)" do
    sign_in_through_form(searcher)
    target

    get account_lookup_path, params: { readable_id: [ "#ABC-1234" ] }, headers: PreparedInviteesHelpers::JSON_HEADERS

    expect(response.body).not_to include("Brune")
  end
end
