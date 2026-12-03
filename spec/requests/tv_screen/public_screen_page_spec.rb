require "rails_helper"

# Acceptance (ticket "Écran : page publique du mode TV (bandeau « fin du mode
# TV dans 1 h » et page « introuvable »)"), server side.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - GET /tv/:slug with a usable link renders, in the `tv_screen` layout, one
#   island container `<div data-island="tv_screen" data-island-props="...">`
#   whose props are exactly `partyId` (id of the party of the link, needed to
#   subscribe to `TvChannel`) and `labels` (texts of config/locales/fr.yml,
#   at least `ending_soon`); nothing else of the party (no name, no slug, no
#   secret). The page loads the Vite entry point `application`;
# - the banner text is the locale key `tv_screens.ending_soon`,
#   "Fin du mode TV dans 1 h";
# - the browser side (banner, reload) is covered by
#   app/frontend/components/TvScreen.test.jsx.
RSpec.describe "TV screen public page", type: :request do
  include TvLinkHelpers
  include AccountsHelpers

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:gm) { create(:user) }
  let!(:opened) do
    create(:party_membership, :game_master, party: party, user: gm)
    open_link(party, gm)
  end
  let(:page) { tv_get(slug_of(opened["url"])) }
  let(:document) { Nokogiri::HTML(page.body) }
  let(:island) { document.css('[data-island="tv_screen"]') }
  let(:island_props) { JSON.parse(island.first&.[]("data-island-props") || "{}") }

  before { use_test_queue_adapter }

  after { restore_queue_adapter }

  describe "an unknown, an expired and a revoked link get 404s with bodies identical to the character" do
    it "answers the three of them with the common not-found page of the application, naming no party" do
      unknown = tv_get("2026-10-04-les-brumes-dys-#{random_secret}")
      expired = travel_to(Time.current + 12.hours + 1.minute) { tv_get(slug_of(opened["url"])) }
      session = open_session
      login(session, gm)
      api(session, :delete, link_path(party))
      revoked = tv_get(slug_of(opened["url"]))

      [ unknown, expired, revoked ].each { |response| expect(response).to have_http_status(:not_found) }
      expect([ expired.body, revoked.body ]).to all(eq(unknown.body))
      expect(unknown.body).to eq(Rails.public_path.join("404.html").read)
      expect(unknown.body).not_to match(/brumes|\bYs\b/i)
    end
  end

  describe "the page of a live link: generic title, noindex, no interactive control, no pairing code" do
    it "answers 200 with a title that does not contain « Brumes »" do
      title = document.at_css("title")&.text.to_s

      expect(page).to have_http_status(:ok)
      expect(title).to be_present
      expect(title).not_to match(/brumes/i)
    end

    it "carries a noindex directive" do
      by_meta = document.css('meta[name="robots"]').any? { |meta| meta["content"].to_s.include?("noindex") }

      expect(by_meta || page.headers["X-Robots-Tag"].to_s.include?("noindex")).to be(true)
    end

    it "contains no button, link, input, select nor textarea" do
      controls = document.css("button, a[href], input, select, textarea")

      expect(controls.map(&:name)).to be_empty
    end

    it "shows no pairing code nor any mention of one" do
      expect(document.at_css("body")&.text.to_s).not_to match(/appairage|\b7QR/i)
    end

    it "mounts the TV screen island once, with the party id and the texts only" do
      expect(island.size).to eq(1)
      expect(island_props.keys).to contain_exactly("partyId", "labels")
      expect(island_props["partyId"]).to eq(party.id)
    end

    it "hands no datum of the party but its id to the island (no name, slug nor secret)" do
      raw = island.first&.[]("data-island-props").to_s

      expect(island.size).to eq(1)
      expect(raw).not_to match(/brumes|les-brumes/i)
      expect(raw).not_to include(secret_of(opened["url"]))
    end

    it "loads the Vite entry point that mounts the island" do
      expect(document.css("script[src]").map { |script| script["src"] }).to include(a_string_matching(/application/))
    end
  end

  describe "the banner « Fin du mode TV dans 1 h » comes from config/locales/fr.yml" do
    it "is the locale text tv_screens.ending_soon" do
      expect(I18n.t("tv_screens.ending_soon", default: nil)).to eq("Fin du mode TV dans 1 h")
    end

    it "is handed to the island as labels.ending_soon, from the locale file" do
      expect(island_props.dig("labels", "ending_soon")).to eq(I18n.t("tv_screens.ending_soon", default: nil))
      expect(island_props.dig("labels", "ending_soon")).to be_present
    end
  end

  describe "the page is styled by the design system only" do
    it "renders no style= attribute" do
      expect(page).to have_http_status(:ok)
      expect(page.body).not_to match(/\sstyle=/)
    end
  end
end
