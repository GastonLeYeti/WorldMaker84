require "rails_helper"

# A creation with a guest list reveals which readable identifiers exist: it is
# limited per account, like the lookup of an identifier.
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
    expect(text).to include(I18n.t("parties.prepared_invitees.errors.rate_limited"))
    expect(text).not_to include(I18n.t("parties.prepared_invitees.errors.unknown", readable_id: "#ZZZ-0000"))
  end

  it "does not count the creations without a guest list" do
    (DeviseRateLimited::LIMIT + 1).times { submit }

    expect(response).to have_http_status(:unprocessable_content)
  end
end
