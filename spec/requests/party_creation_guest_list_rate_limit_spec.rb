require "rails_helper"

# A creation with a guest list reveals which readable identifiers exist: it
# falls under the limit per account of every creation of a party.
RSpec.describe "Rate limit of the creations carrying a guest list", type: :request do
  include AccountsHelpers
  include PartyCreationHelpers

  let(:gm) { create(:user) }

  before { sign_in_through_form(gm) }

  def submit(invitee_ids: nil)
    entries = { name: "Table", universe_id: "blank", size: "unknown", invitee_ids: invitee_ids }.compact
    post "/parties", params: { party: entries }, headers: { "X-CSRF-Token" => page_csrf_token }
  end

  it "answers 429 beyond the limit, without naming any identifier nor writing anything" do
    DeviseRateLimited::LIMIT.times { submit(invitee_ids: [ "#ZZZ-0000" ]) }
    expect(response).to have_http_status(:unprocessable_content)

    expect { submit(invitee_ids: [ "#ZZZ-0000" ]) }.not_to change(Party, :count)
    expect(response).to have_http_status(:too_many_requests)
    text = CGI.unescapeHTML(response.body)
    expect(text).to include(I18n.t("parties.creation.errors.rate_limited"))
    expect(text).not_to include(I18n.t("parties.prepared_invitees.errors.unknown", readable_id: "#ZZZ-0000"))
  end

  it "counts the creations with and without a guest list together" do
    (DeviseRateLimited::LIMIT / 2).times { submit }
    (DeviseRateLimited::LIMIT / 2).times { submit(invitee_ids: [ "#ZZZ-0000" ]) }
    expect(response).to have_http_status(:unprocessable_content)

    submit

    expect(response).to have_http_status(:too_many_requests)
  end
end
