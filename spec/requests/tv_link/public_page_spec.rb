require "rails_helper"

# Acceptance (ticket "Lien du mode TV"): the public page `/tv/...`.
RSpec.describe "TV link public page", type: :request do
  include TvLinkHelpers
  include AccountsHelpers

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  describe "one and the same 404 for an unknown, an expired and a cut or replaced link" do
    let!(:opened) { open_link(party, gm) }
    let(:secret) { secret_of(opened["url"]) }

    def not_found_for_unknown
      tv_get("2026-10-04-les-brumes-dys-#{random_secret}")
    end

    it "answers 200 to the live link, without any account" do
      response = tv_get(slug_of(opened["url"]))

      expect(response).to have_http_status(:ok)
    end

    it "answers the same 404 to a link nobody ever issued" do
      expect(not_found_for_unknown).to have_http_status(:not_found)
    end

    it "answers an expired link exactly like an unknown one" do
      baseline = not_found_for_unknown
      travel_to(Time.current + 12.hours + 1.minute) do
        response = tv_get(slug_of(opened["url"]))

        expect(response).to have_http_status(:not_found)
        expect(comparable_body(response)).to eq(comparable_body(baseline))
        expect(comparable_headers(response)).to eq(comparable_headers(baseline))
      end
    end

    it "answers a cut link exactly like an unknown one" do
      baseline = not_found_for_unknown
      session = open_session
      login(session, gm)
      api(session, :delete, link_path(party))

      response = tv_get(slug_of(opened["url"]))

      expect(response).to have_http_status(:not_found)
      expect(comparable_body(response)).to eq(comparable_body(baseline))
      expect(comparable_headers(response)).to eq(comparable_headers(baseline))
    end

    it "answers a replaced (regenerated) link exactly like an unknown one" do
      baseline = not_found_for_unknown
      session = open_session
      login(session, gm)
      api(session, :post, "#{link_path(party)}/regenerate")

      response = tv_get(slug_of(opened["url"]))

      expect(response).to have_http_status(:not_found)
      expect(comparable_body(response)).to eq(comparable_body(baseline))
      expect(comparable_headers(response)).to eq(comparable_headers(baseline))
    end

    it "never mentions the party name nor any trace of its existence in the 404" do
      session = open_session
      login(session, gm)
      api(session, :delete, link_path(party))

      response = tv_get(slug_of(opened["url"]))

      expect(response.body).not_to match(/Brumes|brumes|Ys/)
      expect(response.headers.to_h.values.join(" ")).not_to match(/brumes/i)
    end
  end

  describe "only the secret counts" do
    let!(:opened) { open_link(party, gm) }
    let(:secret) { secret_of(opened["url"]) }

    it "grants access with the right secret whatever the decorative date and name" do
      response = tv_get(decorated(secret, date: "1999-12-31", name: "tout-autre-nom"))

      expect(response).to have_http_status(:ok)
    end

    it "gives the common 404 to a wrong secret even with the exact date and name" do
      exact_prefix = slug_of(opened["url"]).delete_suffix(secret)
      baseline = tv_get("2026-10-04-x-#{random_secret}")

      response = tv_get("#{exact_prefix}#{random_secret}")

      expect(response).to have_http_status(:not_found)
      expect(comparable_body(response)).to eq(comparable_body(baseline))
    end

    it "gives the common 404 to a secret that differs only by its last character" do
      tampered = secret[0..-2] + (secret.end_with?("a") ? "b" : "a")

      expect(tv_get(decorated(tampered))).to have_http_status(:not_found)
    end

    it "gives the common 404 to a truncated secret" do
      expect(tv_get(decorated(secret[0, 31]))).to have_http_status(:not_found)
    end
  end

  describe "the page does not leak the link by referrer, indexing or title" do
    let!(:opened) { open_link(party, gm) }
    let(:page) { tv_get(slug_of(opened["url"])) }

    it "sends Referrer-Policy: no-referrer" do
      expect(page.headers["Referrer-Policy"]).to eq("no-referrer")
    end

    it "forbids indexing by header or by meta robots tag" do
      by_header = page.headers["X-Robots-Tag"].to_s.include?("noindex")
      by_meta = page.body.match?(/<meta[^>]+name=["']robots["'][^>]+noindex/i)

      expect(by_header || by_meta).to be(true)
    end

    it "carries a generic title without the party name" do
      title = page.body[%r{<title>(.*?)</title>}m, 1]

      expect(title).to be_present
      expect(title).not_to match(/brumes/i)
    end

    it "contains no datum of the party (name, slug) in its HTML" do
      expect(page.body).not_to match(/Brumes|brumes|les-brumes/)
    end
  end
end
