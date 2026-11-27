require "rails_helper"

# Acceptance (ticket "Fermer une partie (MJ uniquement)"), criteria 4 to 6: the
# name must be typed again exactly (checked by the server, on a forged request
# too), only a "ready" party that is still open is closed, closing one party
# touches no other. The status and the closing date never come from the
# request. The contract is in spec/support/party_closing_helpers.rb.
RSpec.describe "Closing a party: confirmation, status and forged requests", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyClosingHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:party) { ready_party }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(game_master) }

  it "has its two refusal messages in config/locales/fr.yml" do
    translations = YAML.load_file(Rails.root.join("config/locales/fr.yml")).dig("fr", "parties", "close", "errors")

    expect(translations&.fetch("name_mismatch", nil)).to be_present
    expect(translations&.fetch("not_ready", nil)).to be_present
  end

  describe "the name typed again (forged request, valid CSRF token)" do
    {
      "no name at all" => nil,
      "an empty name" => "",
      "a blank name" => "   ",
      "a truncated name" => "Les Brumes",
      "a name with something more" => "Les Brumes d'Ys II",
      "the name of another table" => "Table de quelqu'un d'autre"
    }.each do |label, typed|
      it "refuses #{label} with the message of fr.yml and does not close the party" do
        params = typed.nil? ? {} : { name_confirmation: typed }

        post_close(party, params)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response_text).to include(message("name_mismatch"))
        expect(closed_at_of(party)).to be_nil
        expect(status_of(party)).to eq(Party.statuses.fetch("ready"))
      end
    end

    it "refuses a name sent as a list or a hash (no server error) and does not close the party" do
      [ { name_confirmation: [ party.name ] }, { name_confirmation: { value: party.name } } ].each do |params|
        post_close(party, params)

        expect(response.status).to be_between(400, 499)
        expect(closed_at_of(party)).to be_nil
      end
    end

    it "refuses the exact name of a party the game master leads elsewhere" do
      other = ready_party(name: "La Citadelle")
      create(:party_membership, :game_master, party: other, user: game_master)

      post_close(party, name_confirmation: other.name)

      expect(response).to have_http_status(:unprocessable_content)
      expect(closed_count).to eq(0)
    end

    it "accepts the exact name and closes the party" do
      post_close(party, name_confirmation: "Les Brumes d'Ys")

      expect(response.successful? || response.redirect?).to be(true)
      expect(closed_at_of(party)).not_to be_nil
    end
  end

  describe "only a « prête » party that is still open can be closed" do
    %i[generating failed].each do |status|
      it "refuses a party #{status} even with the exact name, keeps its status and closes nothing" do
        unfit = create(:party, status, name: "Table #{status}")
        create(:party_membership, :game_master, party: unfit, user: game_master)
        stored = status_of(unfit)

        post_close(unfit, name_confirmation: unfit.name)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response_text).to include(message("not_ready"))
        expect(status_of(unfit)).to eq(stored)
        expect(closed_at_of(unfit)).to be_nil
      end
    end

    it "refuses a party that is already closed and leaves its closing date untouched" do
      close_directly(party, at: Time.utc(2026, 9, 1, 8, 0, 0))

      post_close(party, name_confirmation: party.name)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response_text).to include(message("not_ready"))
      expect(closed_at_of(party)).to eq(Time.utc(2026, 9, 1, 8, 0, 0))
    end

    it "offers no route to reopen a closed party" do
      reopening = Rails.application.routes.routes.select do |route|
        route.path.spec.to_s.include?("/parties") && (route.defaults[:action].to_s + route.path.spec.to_s).match?(/reopen|re_open|reactivate|unclose|restore/i)
      end

      expect(reopening.map { |route| route.path.spec.to_s }).to be_empty
    end

    it "does not reopen a closed party through a forged PATCH, PUT or DELETE on the party or on the closing route" do
      close_directly(party)
      token = page_csrf_token

      [ "/parties/#{party.id}", close_path(party), "/parties/#{party.id}/reopen" ].each do |path|
        %i[patch put delete].each do |verb|
          send(verb, path, params: { closed_at: "", party: { closed_at: "" } }, headers: { "X-CSRF-Token" => token })
        end
      end

      expect(closed_at_of(party)).to eq(Time.utc(2026, 9, 1, 8, 0, 0))
    end
  end

  describe "a successful closing" do
    it "stores the closing date in UTC, set by the server, and leaves the status « prête »" do
      travel_to(Time.utc(2026, 10, 7, 12, 30, 0)) { post_close(party, name_confirmation: party.name) }

      expect(Party.columns_hash.fetch("closed_at").type).to eq(:datetime)
      expect(closed_at_of(party)).to be_within(1.second).of(Time.utc(2026, 10, 7, 12, 30, 0))
      expect(party.reload.closed?).to be(true)
      expect(status_of(party)).to eq(Party.statuses.fetch("ready"))
    end

    it "closes that party only: the other parties, including those the game master leads, stay open" do
      led = ready_party(name: "La Citadelle")
      create(:party_membership, :game_master, party: led, user: game_master)
      played = create(:party, :ready)
      create(:party_membership, :player, party: played, user: game_master)
      untouched = create(:party, :generating)

      post_close(party, name_confirmation: party.name)

      expect(closed_count).to eq(1)
      expect(closed_at_of(party)).not_to be_nil
      [ led, played, untouched ].each { |other| expect(closed_at_of(other)).to be_nil }
    end

    it "keeps the memberships and the data of the party (nothing is deleted)" do
      counts = [ PartyMembership.count, Party.count ]

      post_close(party, name_confirmation: party.name)

      expect(closed_at_of(party)).not_to be_nil
      expect([ PartyMembership.count, Party.count ]).to eq(counts)
    end

    it "keeps the party readable by its members: the player's party tab still opens" do
      post_close(party, name_confirmation: party.name)
      expect(closed_at_of(party)).not_to be_nil
      delete "/users/sign_out", headers: { "X-CSRF-Token" => page_csrf_token }
      sign_in_through_form(player)

      get TabRegistry.find(:party, :player).path_for(party)

      expect(response).to have_http_status(:ok)
      expect(response_text).to include(party.name)
    end
  end

  describe "the status and the closing date are never request parameters" do
    it "ignores a forged status, closing date and name sent along with the exact name" do
      travel_to(Time.utc(2026, 10, 7, 12, 30, 0)) do
        post_close(party, name_confirmation: party.name, status: "failed", closed_at: "2000-01-01T00:00:00Z",
                          party: { status: "failed", closed_at: "2000-01-01T00:00:00Z", name: "Hacked" })
      end

      reloaded = Party.find(party.id)
      expect(reloaded.name).to eq("Les Brumes d'Ys")
      expect(reloaded.status).to eq(Party.statuses.fetch("ready"))
      expect(reloaded.closed_at).to be_within(1.second).of(Time.utc(2026, 10, 7, 12, 30, 0))
    end

    it "does not let a forged status make a party that is still generating closable" do
      generating = create(:party, :generating, name: "Table en cours")
      create(:party_membership, :game_master, party: generating, user: game_master)

      post_close(generating, name_confirmation: generating.name, status: "ready", party: { status: "ready" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(status_of(generating)).to eq(Party.statuses.fetch("generating"))
      expect(closed_at_of(generating)).to be_nil
    end

    it "does not set the closing date on a refused request that forges it" do
      post_close(party, name_confirmation: "wrong", closed_at: Time.current.iso8601, party: { closed_at: Time.current.iso8601 })

      expect(closed_at_of(party)).to be_nil
    end

    it "never whitelists status or closed_at in a controller (strong parameters)" do
      offenders = Dir[Rails.root.join("app/controllers/**/*.rb").to_s].select do |file|
        File.read(file).scan(/\.(?:permit|expect)\((.*?)\)\s*$/m).flatten.any? { |args| args.match?(/:status\b|\bstatus:|:closed_at\b|\bclosed_at:/) }
      end

      expect(offenders).to be_empty, "status or closed_at whitelisted in #{offenders.join(', ')}"
    end
  end
end
