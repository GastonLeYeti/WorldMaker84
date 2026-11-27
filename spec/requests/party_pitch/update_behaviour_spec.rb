require "rails_helper"

# Acceptance (ticket "Pitch d'une partie"), criteria 3 to 6: changing the pitch
# does not touch the Bible nor start a generation; an empty pitch and a pitch
# foreign to the genre of the universe are accepted as they are; a pitch beyond
# the technical bound is refused with the locale message; the pitch is always
# displayed escaped. The contract is at the top of
# spec/support/party_pitch_helpers.rb.
RSpec.describe "Pitch of a party: what the game master may write", type: :request do
  include AccountsHelpers
  include ActiveJob::TestHelper
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyPitchHelpers

  let(:party) { ready_party }
  let!(:game_master) { gm_of(party) }

  around { |example| with_forgery_protection { with_test_queue_adapter { example.run } } }

  before { sign_in_through_form(game_master) }

  describe "no regeneration, Bible untouched" do
    it "records the new pitch, leaves every other attribute (the Bible included) identical, and enqueues no job" do
      before = untouched_attributes(party)

      expect do
        patch_pitch(party, party: { pitch: "Un village isolé, envahi de zombies" })
        perform_enqueued_jobs
      end.not_to have_enqueued_job

      expect(response.status).to be_between(200, 399)
      expect(pitch_of(party)).to eq("Un village isolé, envahi de zombies")
      expect(untouched_attributes(party)).to eq(before)
    end

    it "does not call the generation service (neither the launch nor the generation itself)" do
      allow(PartyGeneration).to receive(:launch)
      allow(PartyGeneration).to receive(:generate)

      patch_pitch(party, party: { pitch: "Un village isolé, envahi de zombies" })
      perform_enqueued_jobs

      expect(PartyGeneration).not_to have_received(:launch)
      expect(PartyGeneration).not_to have_received(:generate)
    end
  end

  describe "a free text, even empty or foreign to the genre of the universe" do
    it "accepts an empty pitch and stores it as empty" do
      patch_pitch(party, party: { pitch: "" })

      expect(response.status).to be_between(200, 399)
      expect(pitch_of(party).to_s).to eq("")
    end

    it "accepts a pitch about zombies on a Far-West party and stores it as typed" do
      text = "Des zombies envahissent Dusty Gulch.\n  Le shérif a disparu !"
      patch_pitch(party, party: { pitch: text })

      expect(response.status).to be_between(200, 399)
      expect(pitch_of(party)).to eq(text)
    end

    it "lets a party be created without any pitch" do
      expect(FactoryBot.build(:party, name: "Sans pitch")).to be_valid
      expect(FactoryBot.create(:party, name: "Sans pitch").pitch.to_s).to eq("")
    end
  end

  describe "technical bound on the size" do
    it "declares a wide bound (at least 5000 characters)" do
      expect(Party::PITCH_MAX_LENGTH).to be >= 5000
    end

    it "accepts a pitch of exactly the bound" do
      patch_pitch(party, party: { pitch: "a" * Party::PITCH_MAX_LENGTH })

      expect(response.status).to be_between(200, 399)
      expect(pitch_of(party).length).to eq(Party::PITCH_MAX_LENGTH)
    end

    it "refuses a pitch one character over the bound with the locale message and keeps the previous pitch" do
      patch_pitch(party, party: { pitch: "a" * (Party::PITCH_MAX_LENGTH + 1) })

      expect(response).to have_http_status(:unprocessable_content)
      expect(response_text).to include(message)
      expect(message).not_to match(/translation missing/i)
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end

    it "makes the model invalid beyond the bound and valid at the bound" do
      expect(FactoryBot.build(:party, name: "T", pitch: "a" * (Party::PITCH_MAX_LENGTH + 1))).not_to be_valid
      expect(FactoryBot.build(:party, name: "T", pitch: "a" * Party::PITCH_MAX_LENGTH)).to be_valid
    end
  end

  describe "display of the pitch" do
    let(:script) { "<script>alert(1)</script>" }

    it "shows a script pitch as escaped text: no script element, no injected markup" do
      set_pitch(party, script)

      get "#{pitch_path(party)}/edit"
      html = Nokogiri::HTML(response.body)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(script)
      expect(html.css("script").map(&:text)).not_to include("alert(1)")
      expect(html.at_css("textarea[name='party[pitch]']")&.text.to_s.strip).to eq(script)
    end

    it "shows an event-handler pitch without creating any element or attribute" do
      payload = %(<img src=x onerror="alert(1)">)
      set_pitch(party, payload)

      get "#{pitch_path(party)}/edit"
      html = Nokogiri::HTML(response.body)

      expect(html.css("img[onerror]")).to be_empty
      expect(html.css("[onerror]")).to be_empty
      expect(html.at_css("textarea[name='party[pitch]']")&.text.to_s.strip).to eq(payload)
    end

    it "stores a script pitch as typed (escaping is done when displaying, not when saving)" do
      patch_pitch(party, party: { pitch: script })

      expect(pitch_of(party)).to eq(script)
    end
  end
end
