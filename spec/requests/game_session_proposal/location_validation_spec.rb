require "rails_helper"

# Acceptance, criterion 3: "autre lieu" without free text and an unknown location
# are refused with a message from config/locales/fr.yml; no session is created
# and no e-mail is queued.
RSpec.describe "Session of a party: invalid location", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record, token and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }

  before do
    login(gm)
  end

  def french_message(attribute, **attributes)
    I18n.with_locale(:fr) do
      record = GameSession.new({ party: party, author: gm, starts_at: now + 1.week, duration_minutes: 60 }.merge(attributes))
      record.valid?
      record.errors[attribute].first
    end
  end

  def expect_refused_with(message)
    expect(response).to have_http_status(:unprocessable_content)
    expect(message).to be_present
    expect(message).not_to include("translation missing")
    expect(response.body).to include(message)
    expect(GameSession.count).to eq(0)
    expect(enqueued_jobs).to be_empty
  end

  it "refuses \"autre lieu\" without free text" do
    send_json(:post, collection_path(party), params: proposal(location: "other"))

    expect_refused_with(french_message(:location_details, location: "other"))
  end

  it "refuses \"autre lieu\" with a blank free text" do
    send_json(:post, collection_path(party), params: proposal(location: "other", location_details: "   "))

    expect_refused_with(french_message(:location_details, location: "other", location_details: "   "))
  end

  it "refuses an unknown location, with an \"inclusion\" message translated in config/locales/fr.yml" do
    translated = I18n.exists?("activerecord.errors.models.game_session.attributes.location.inclusion", :fr) ||
                 I18n.exists?("errors.messages.inclusion", :fr)
    expect(translated).to be(true), "the French message of an unlisted location is missing from config/locales/fr.yml"

    send_json(:post, collection_path(party), params: proposal(location: "on_the_moon"))

    expect_refused_with(french_message(:location, location: "on_the_moon"))
  end
end
