require "rails_helper"

# The pitch page lives in the content frame of the party shell: Turbo submits
# its form inside that frame, follows the redirect and keeps the frame only.
# The save confirmation must therefore be rendered inside the frame (and
# announced), never only by the application layout outside of it.
RSpec.describe "Pitch of a party: save confirmation", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyPitchHelpers

  let(:party) { ready_party }
  let!(:game_master) { gm_of(party) }
  let(:frame_headers) { { "Turbo-Frame" => TabRailComponent::CONTENT_FRAME } }
  let(:confirmation) { I18n.t("parties.pitch.success", locale: :fr) }

  around { |example| with_forgery_protection { example.run } }

  before do
    sign_in_through_form(game_master)
    get DashboardController::PATH # consumes the flash of the sign-in
  end

  def content_frame = Nokogiri::HTML(response.body).at_css("turbo-frame##{TabRailComponent::CONTENT_FRAME}")

  it "shows the confirmation inside the content frame, announced as a status, after a save submitted in the frame" do
    patch pitch_path(party), params: { party: { pitch: "Un village isolé, envahi de zombies" } },
                             headers: frame_headers.merge("X-CSRF-Token" => page_csrf_token)
    expect(response).to redirect_to("#{pitch_path(party)}/edit")

    get response.location, headers: frame_headers

    status = content_frame&.at_css("[role=status]")
    expect(status&.text.to_s.squish).to eq(confirmation)
  end

  it "shows the confirmation once on the page, not a second time outside of the frame" do
    patch_pitch(party, party: { pitch: "Un autre pitch" })
    follow_redirect!

    expect(Nokogiri::HTML(response.body).text.scan(confirmation).size).to eq(1)
  end

  it "writes the bound of the hint with a non-breaking space, so that it never wraps" do
    get "#{pitch_path(party)}/edit"

    expect(Nokogiri::HTML(response.body).at_css("#party_pitch-hint")&.text).to match(/\d\u00A0\d{3}/)
  end

  it "shows no confirmation when the page is opened without a save" do
    get "#{pitch_path(party)}/edit"

    expect(content_frame&.at_css("[role=status]")&.text.to_s.strip).to eq("")
    expect(response.body).not_to include(confirmation)
  end
end
