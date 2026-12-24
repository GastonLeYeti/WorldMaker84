require "rails_helper"

# Acceptance (ticket "Liste d'invités préparée à la création d'une partie :
# enregistrée sans envoi, lue par le MJ dans l'onglet Partie"), criteria 1 to 4.
# The contract is described at the top of
# spec/support/prepared_invitees_helpers.rb.
RSpec.describe "Prepared guest list of a party", type: :request do
  include AccountsHelpers
  include PartyGenerationJobHelpers
  include PartyCreationHelpers
  include PreparedInviteesHelpers

  around do |example|
    with_test_queue_adapter { with_forgery_protection { example.run } }
  end

  let(:game_master) { create(:user, pseudo: "Gaston") }
  let!(:official) { official_universe_with_content }
  let(:guests) { %w[#ABC-1234 #DEF-5678 #GHI-9012].map { |id| account_with_readable_id(id) } }

  def created_party = Party.order(:id).last

  def create_with_invitees(readable_ids)
    create_party(creation_params(universe_id: official.id, invitee_ids: readable_ids))
  end

  describe "criterion 1: the creation sends nothing" do
    before { sign_in_through_form(game_master) }

    it "creates no PartyInvitation, sends no e-mail and broadcasts nothing to the 3 listed accounts" do
      ActionMailer::Base.deliveries.clear

      create_with_invitees(guests.map(&:readable_id))

      expect(response).to have_http_status(:redirect)
      expect(PartyInvitation.where(party_id: created_party.id)).to be_empty
      expect(ActionMailer::Base.deliveries).to be_empty
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs.map { |job| job[:job] }).not_to include(ActionMailer::MailDeliveryJob)
      guests.each { |guest| expect(invitation_broadcasts_to(guest)).to be_empty }
    end

    it "stores the list with the party: the game master reads the 3 accounts back" do
      create_with_invitees(guests.map(&:readable_id))

      read_prepared_invitees(created_party)

      expect(response).to have_http_status(:ok)
      expect(json_body.fetch("prepared_invitees").map { |entry| entry["readable_id"] })
        .to match_array(guests.map(&:readable_id))
    end
  end

  describe "criterion 2: only the game master reads the list, never an e-mail address" do
    let(:player) { create(:user) }
    let(:stranger) { create(:user) }

    before do
      sign_in_through_form(game_master)
      create_with_invitees(guests.map(&:readable_id))
      create(:party_membership, :player, party: created_party, user: player)
      reset!
    end

    it "gives the game master only the pseudo and the readable identifier of each person" do
      sign_in_through_form(game_master)

      read_prepared_invitees(created_party)

      entries = json_body.fetch("prepared_invitees")
      expect(entries.map(&:keys).uniq).to eq([ %w[pseudo readable_id] ])
      expect(entries).to match_array(guests.map { |guest| { "pseudo" => guest.pseudo, "readable_id" => guest.readable_id } })
      guests.each { |guest| expect(response.body).not_to include(guest.email) }
      expect(response.body).not_to match(/@example\.com|"email"/)
    end

    it "answers 404 to a player of the table forging the request" do
      sign_in_through_form(player)

      read_prepared_invitees(created_party)

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(guests.first.readable_id)
    end

    it "answers a stranger the very same 404 as for a party that does not exist" do
      sign_in_through_form(stranger)

      read_prepared_invitees(created_party)
      foreign = [ response.status, response.body ]
      get "/parties/987654321/prepared_invitees", headers: PreparedInviteesHelpers::JSON_HEADERS

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body ]).to eq(foreign)
    end

    it "refuses an anonymous visitor (401 in JSON, redirect to sign-in in HTML)" do
      read_prepared_invitees(created_party)
      expect(response).to have_http_status(:unauthorized)

      get prepared_invitees_path(created_party)
      expect(response).to redirect_to("/users/sign_in")
    end
  end

  describe "criterion 3: an invalid list refuses the whole creation" do
    let(:deleted) { account_with_readable_id("#DEL-0001") }

    before { sign_in_through_form(game_master) }

    def expect_refused_without_write(readable_ids)
      before = creation_row_counts
      create_with_invitees(readable_ids)

      expect(response).to have_http_status(:unprocessable_content)
      expect(creation_row_counts).to eq(before)
      expect(PartyInvitation.count).to eq(0)
      expect(enqueued_generation_jobs).to be_empty
    end

    def body_text = CGI.unescapeHTML(response.body)

    it "has every refusal message in config/locales/fr.yml" do
      %w[unknown duplicate self too_many].each do |key|
        expect(I18n.exists?("parties.prepared_invitees.errors.#{key}", :fr)).to be(true), "missing #{key}"
      end
    end

    it "refuses 11 identifiers" do
      eleven = (1..11).map { |n| account_with_readable_id(format("#ONZ-%04d", n)).readable_id }

      expect_refused_without_write(eleven)
      expect(body_text).to include(error_message(:too_many))
    end

    it "accepts 10 identifiers (control of the bound)" do
      ten = (1..10).map { |n| account_with_readable_id(format("#DIX-%04d", n)).readable_id }

      create_with_invitees(ten)

      expect(response).to have_http_status(:redirect)
    end

    it "refuses an unknown identifier, naming it" do
      expect_refused_without_write([ guests.first.readable_id, "#ZZZ-0000" ])
      expect(body_text).to include("#ZZZ-0000", error_message(:unknown, "#ZZZ-0000"))
    end

    it "refuses a deleted account like an unknown one, naming it" do
      delete_account!(deleted)

      expect_refused_without_write([ deleted.readable_id ])
      expect(body_text).to include(error_message(:unknown, deleted.readable_id))
    end

    it "refuses a duplicate, naming it" do
      expect_refused_without_write([ guests.first.readable_id, guests.first.readable_id ])
      expect(body_text).to include(error_message(:duplicate, guests.first.readable_id))
    end

    it "refuses the identifier of the game master himself, naming it" do
      expect_refused_without_write([ game_master.readable_id ])
      expect(body_text).to include(error_message(:self, game_master.readable_id))
    end

    it "gives one message per faulty identifier" do
      expect_refused_without_write([ "#ZZZ-0000", "#YYY-1111", game_master.readable_id ])
      expect(body_text).to include(error_message(:unknown, "#ZZZ-0000"), error_message(:unknown, "#YYY-1111"),
                                   error_message(:self, game_master.readable_id))
    end
  end

  describe "criterion 4: inviting or removing a person empties the list" do
    let(:abc) { account_with_readable_id("#ABC-1234") }
    let(:def_account) { account_with_readable_id("#DEF-5678") }

    before do
      sign_in_through_form(game_master)
      create_with_invitees([ abc.readable_id, def_account.readable_id ])
    end

    it "invites #ABC-1234 from the Partie tab, removes #DEF-5678 without inviting: one pending invitation, empty list" do
      party = created_party

      post "/parties/#{party.id}/invitations", params: { party_invitation: { readable_id: "#ABC-1234" } },
                                                headers: json_mutation_headers
      expect(response).to have_http_status(:created)

      delete prepared_invitees_path(party), params: { readable_id: "#DEF-5678" }, headers: json_mutation_headers
      expect(response.status).to be_between(200, 299)

      expect(PartyInvitation.where(party_id: party.id).pluck(:invited_user_id)).to eq([ abc.id ])
      read_prepared_invitees(party)
      expect(json_body.fetch("prepared_invitees")).to eq([])
    end

    it "refuses the removal to a player of the table (404) and keeps the list" do
      party = created_party
      player = create(:user)
      create(:party_membership, :player, party: party, user: player)
      reset!
      sign_in_through_form(player)

      delete prepared_invitees_path(party), params: { readable_id: "#DEF-5678" }, headers: json_mutation_headers

      expect(response).to have_http_status(:not_found)
      reset!
      sign_in_through_form(game_master)
      read_prepared_invitees(party)
      expect(json_body.fetch("prepared_invitees").map { |entry| entry["readable_id"] }).to match_array(%w[#ABC-1234 #DEF-5678])
    end
  end
end
