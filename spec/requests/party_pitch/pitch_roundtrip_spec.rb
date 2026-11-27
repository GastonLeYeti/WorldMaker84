require "rails_helper"

# Non-regression (Trello JudvG6JI): saving the pitch without touching it, as a
# browser would submit it (value read from the field by an HTML5 parser, Turbo
# Accept header), never changes the stored text.
RSpec.describe "Pitch round trip without edit", type: :request do
  include AccountsHelpers
  include ActiveJob::TestHelper
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyPitchHelpers

  TURBO_ACCEPT = "text/vnd.turbo-stream.html, text/html, application/xhtml+xml".freeze

  let(:party) { ready_party(pitch: "Une brume…") }
  let!(:game_master) { gm_of(party) }
  let(:edit_path) { "#{pitch_path(party)}/edit" }

  around { |example| with_forgery_protection { with_test_queue_adapter { example.run } } }

  before { sign_in_through_form(game_master) }

  def textarea = Nokogiri::HTML5(response.body).at_css("textarea[name='party[pitch]']")

  def field_value = textarea&.text

  # Submits the field value like Turbo does, then follows the redirect.
  def save_untouched_with_turbo
    get edit_path
    token = response.body[/name="csrf-token" content="([^"]+)"/, 1]
    patch pitch_path(party), params: { party: { pitch: field_value } },
                             headers: { "X-CSRF-Token" => token, "Accept" => TURBO_ACCEPT }
    follow_redirect!
  end

  it "keeps the pitch exactly the same after three successive Turbo saves without edit" do
    3.times do
      save_untouched_with_turbo

      expect(pitch_of(party)).to eq("Une brume…")
    end
  end

  it "shows in the field, right after a Turbo save, a value strictly equal to the stored pitch" do
    save_untouched_with_turbo

    expect(response).to have_http_status(:ok)
    expect(field_value).to eq(pitch_of(party))
    expect(field_value).to eq("Une brume…")
  end

  it "keeps a pitch that starts on purpose with a line break after a full page load then a save" do
    set_pitch(party, "\nUne brume…")

    save_untouched_with_turbo

    expect(pitch_of(party)).to eq("\nUne brume…")
    expect(field_value).to eq("\nUne brume…")
  end

  it "keeps a pitch starting with several line breaks after three saves" do
    set_pitch(party, "\n\nUne brume…")

    3.times { save_untouched_with_turbo }

    expect(pitch_of(party)).to eq("\n\nUne brume…")
  end

  it "renders a markup pitch escaped before and after a Turbo save, the field staying linked to its label" do
    markup = "<script>alert(1)</script>"
    set_pitch(party, markup)

    get edit_path
    before_save = response.body
    save_untouched_with_turbo

    [ before_save, response.body ].each do |body|
      page = Nokogiri::HTML5(body)
      expect(body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      expect(page.at_css("textarea[name='party[pitch]']").css("script")).to be_empty
      expect(page.css("main script")).to be_empty
      label = page.at_css("label[for='#{page.at_css("textarea[name='party[pitch]']")["id"]}']")
      expect(label).not_to be_nil
    end
    expect(pitch_of(party)).to eq(markup)
  end
end
