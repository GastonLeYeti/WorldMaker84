require "rails_helper"

# Acceptance specs for Trello TUSAgpFb (screen of the creation of a sheet,
# steps 1 and 2), criterion 1 and the dashboard entry of the scope.
# Contract: spec/support/character_creation_screen_helpers.rb.
RSpec.describe "Character creation screen: access", type: :request do
  include_context "table de création de fiche"

  let(:stranger) { create_account(3) }
  let(:other_table_player) { create_account(4).tap { |account| join(other_party, account, player_role) } }
  let(:pending_invitee) { create_account(5).tap { |account| create(:party_invitation, party: party, creator: game_master, invited_user: account) } }
  let(:declined_invitee) { create_account(6).tap { |account| create(:party_invitation, :declined, party: party, creator: game_master, invited_user: account) } }
  let(:unknown_party_id) { Party.maximum(:id).to_i + 1_000 }

  def not_found_body_for_unknown_party
    get "/parties/#{unknown_party_id}/characters/new"
    expect(response).to have_http_status(:not_found)
    response.body
  end

  def expect_nothing_revealed
    text = response.body
    [ race, job, foreign_race, foreign_job ].each do |record|
      expect(text).not_to include(record.name)
      expect(text).not_to include(record.own_skill)
    end
  end

  describe "criterion 1: an account that has not accepted an invitation, a game master or a stranger gets a 404 and no race nor job" do
    it "serves the screen to the player of the table (the reference the refusals are compared with)" do
      sign_in_as(player)
      open_screen(party)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(race.name)
    end

    {
      "the game master of the table" => :game_master,
      "a stranger who belongs to no table" => :stranger,
      "a player of another table" => :other_table_player,
      "an account whose invitation to this table is still pending" => :pending_invitee,
      "an account that declined its invitation to this table" => :declined_invitee
    }.each do |label, account|
      it "answers 404 to #{label}, with the very page of an unknown party, and reveals no race nor job" do
        sign_in_as(public_send(account))
        expected_body = not_found_body_for_unknown_party

        open_screen(party, step: 2, race_id: race.id, job_id: job.id)

        expect(response).to have_http_status(:not_found)
        expect(response.body).to eq(expected_body)
        expect_nothing_revealed
      end
    end

    it "sends a visitor to the sign-in page and reveals no race nor job" do
      open_screen(party, step: 2, race_id: race.id, job_id: job.id)

      expect(response).to redirect_to("/users/sign_in")
      expect_nothing_revealed
    end

    it "answers 404 to a player of another table who forges the URL with the races and jobs of this table" do
      sign_in_as(other_table_player)
      open_screen(party, step: 2, race_id: race.id, job_id: job.id)

      expect(response).to have_http_status(:not_found)
      expect_nothing_revealed
    end

    it "never reveals a race nor a job of another universe forged in the query by the player of the table" do
      sign_in_as(player)
      open_screen(party, step: 2, race_id: foreign_race.id, job_id: foreign_job.id)

      expect(response.status).to eq(200).or eq(404)
      [ foreign_race, foreign_job ].each do |record|
        expect(response.body).not_to include(record.name)
        expect(response.body).not_to include(record.own_skill)
      end
    end

    it "never exposes the e-mail address of the game master nor of the player" do
      sign_in_as(player)
      open_screen(party, step: 2, race_id: race.id, job_id: job.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(game_master.email)
      expect(response.body).not_to include(player.email)
    end
  end

  describe "scope: the dashboard shows the state « invitation acceptée, fiche à créer » towards the screen" do
    def links_to_screen
      get DashboardController::PATH
      Nokogiri::HTML5(response.body).css("a[href]").select { |link| URI(link["href"]).path == screen_path(party) }
    end

    it "links the player of the table who has no sheet to the creation screen, with an accessible name" do
      sign_in_as(player)
      links = links_to_screen

      expect(links).not_to be_empty
      expect(links.map { |link| accessible_name(link.document, link) }).to all(be_present)
    end

    it "offers no such link once the player has a sheet" do
      create(:character, party: party, user: player, race: race, job: job)
      sign_in_as(player)

      expect(links_to_screen).to be_empty
    end

    it "offers no such link to the game master of the table" do
      sign_in_as(game_master)

      expect(links_to_screen).to be_empty
    end
  end
end
