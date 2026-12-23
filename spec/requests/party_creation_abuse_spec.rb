require "rails_helper"

# Protections of the creation of a party against abuse: bounded name, rate
# limit per account, null bytes refused rather than raised.
RSpec.describe "Abuse protections of a party creation", type: :request do
  include AccountsHelpers
  include PartyCreationHelpers

  before { sign_in_through_form(create(:user)) }

  def submit(**overrides) = create_party(creation_params(universe_id: "blank", **overrides))

  def body_text = CGI.unescapeHTML(response.body)

  it "accepts a name of 80 characters" do
    expect { submit(name: "é" * 80) }.to change(Party, :count).by(1)
  end

  it "refuses a name of 81 characters (422) with a French message and writes nothing" do
    before = creation_row_counts
    submit(name: "a" * 81)

    expect(response).to have_http_status(:unprocessable_content)
    expect(body_text).to include("Nom de la partie est trop long (80 caractères maximum)")
    expect(creation_row_counts).to eq(before)
  end

  it "announces the bound on the name field" do
    get "/parties/new", params: { step: 3, universe_id: "blank" }

    expect(Nokogiri::HTML(response.body).at_css("#party-name")["maxlength"]).to eq("80")
  end

  it "bounds the name in the database too" do
    party = create(:party)

    expect { party.update_column(:name, "a" * 81) }
      .to raise_error(ActiveRecord::StatementInvalid, /parties_name_max_length/)
  end

  %i[name pitch].each do |field|
    it "refuses a null byte in the #{field} (422) and writes nothing" do
      before = creation_row_counts
      submit(field => "Brumes\u0000")

      expect(response).to have_http_status(:unprocessable_content)
      expect(creation_row_counts).to eq(before)
    end
  end

  it "refuses a null byte inside a guest identifier (422) and writes nothing" do
    before = creation_row_counts
    submit(invitee_ids: [ "#ZZZ\u0000-0000" ])

    expect(response).to have_http_status(:unprocessable_content)
    expect(creation_row_counts).to eq(before)
  end

  it "answers a lookup of an identifier holding a null byte like an unknown one" do
    get "/account_lookup", params: { readable_id: "#ZZZ\u0000-0000" }, headers: { "ACCEPT" => "application/json" }

    expect(response).to have_http_status(:not_found)
  end

  it "answers 429 beyond 10 creations in 3 minutes and writes nothing" do
    DeviseRateLimited::LIMIT.times { submit }
    before = creation_row_counts
    submit

    expect(response).to have_http_status(:too_many_requests)
    expect(body_text).to include(I18n.t("parties.creation.errors.rate_limited"))
    expect(creation_row_counts).to eq(before)
  end

  it "counts each account separately" do
    DeviseRateLimited::LIMIT.times { submit }
    reset!
    sign_in_through_form(create(:user))

    expect { submit }.to change(Party, :count).by(1)
  end
end
