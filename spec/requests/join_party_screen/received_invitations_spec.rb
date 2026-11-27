require "rails_helper"

# Acceptance specs for Trello lTY5i8LM (screen "Rejoindre une partie"), the
# invitations received: criteria 2, 3 and 4 (full or closed table). The
# nominative invitation names its invitee, so a full or a closed table may be
# told to him (party_invitations.errors.party_full / party_closed); the code
# entry keeps its uniform answer (see code_entry_spec.rb).
# Contract: spec/support/join_party_screen_helpers.rb.
RSpec.describe "Join party screen: invitations received", type: :request do
  include_context "écran Rejoindre une partie"

  let!(:to_brume) { invite(brume, player, kaelen) }
  let!(:to_verger) { invite(verger, player, sylve) }

  def screen_doc
    open_join_screen
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML5(response.body)
  end

  describe "criterion 2: given invitations meant for other accounts, when the player opens the screen, " \
           "then only his own are listed, with the table, the pseudo and the readable identifier of the " \
           "game master, never an e-mail address" do
    let(:foreign_party) { create(:party, :ready, name: "La Table d'Autrui") }
    let!(:to_outsider) { invite(foreign_party, outsider, create(:user, pseudo: "Morgane")) }
    let!(:answered) do
      [ invite(create(:party, :ready, name: "Table Acceptée"), player, create(:user), :accepted),
        invite(create(:party, :ready, name: "Table Refusée"), player, create(:user), :declined),
        invite(create(:party, :ready, name: "Table Révoquée"), player, create(:user), :revoked) ]
    end
    let!(:code_invitation) { create(:party_invitation, :code, party: create(:party, :ready, name: "Table à Code")) }

    before { sign_in_through_form(player) }

    it "lists his two pending invitations in the « Invitations reçues » section" do
      doc = screen_doc
      section = invitations_section(doc)

      expect(section).not_to be_nil
      [ to_brume, to_verger ].each do |invitation|
        expect(plain_text(section)).to include(invitation.party.name)
        expect(section.at_css("form[action$='/invitations/#{invitation.id}/accept']")).not_to be_nil
      end
    end

    it "shows, for each one, the table name, the pseudo and the readable identifier of its game master" do
      doc = screen_doc
      { to_brume => kaelen, to_verger => sylve }.each do |invitation, gm|
        entry = invitation_entry(doc, invitation)

        expect(entry).not_to be_nil, "no entry for « #{invitation.party.name} »"
        expect(plain_text(entry)).to include(invitation.party.name, gm.pseudo, gm.readable_id)
      end
    end

    it "never lists another account's invitation, nor an answered or revoked one, nor a code" do
      doc = screen_doc
      hidden = [ to_outsider, *answered, code_invitation ]

      hidden.each do |invitation|
        expect(plain_text(doc)).not_to include(invitation.party.name)
        expect(accept_form(doc, invitation)).to be_nil
        expect(decline_form(doc, invitation)).to be_nil
      end
      expect(response.body).not_to include(code_invitation.code)
      expect(plain_text(doc)).not_to include("Morgane")
    end

    it "never shows an e-mail address, neither of the game masters nor of any account" do
      body = screen_doc.to_html

      emails_of_all_accounts.each { |email| expect(body).not_to include(email) }
    end

    it "shows the invitations sent by a game master to nobody but their invitee (not to the game master himself)" do
      switch_account_through_form(kaelen)
      doc = screen_doc

      expect(accept_form(doc, to_brume)).to be_nil
      expect(plain_text(doc)).not_to include(player.pseudo)
    end

    it "sends a visitor to the sign-in page" do
      delete "/users/sign_out", headers: { "X-CSRF-Token" => page_csrf_token }
      open_join_screen

      expect(response).to redirect_to("/users/sign_in")
    end
  end

  describe "criterion 3: given an invitation received, when the player accepts it, then declines another, " \
           "then the acceptance is confirmed by an announced feedback and leads to the next step, the refusal " \
           "simply removes the invitation, and in both cases it leaves the list" do
    before { sign_in_through_form(player) }

    it "offers, in the entry of each invitation, a real form « Accepter » and a real form « Refuser » naming the table" do
      doc = screen_doc
      [ to_brume, to_verger ].each do |invitation|
        entry = invitation_entry(doc, invitation)
        accept = submit_button(accept_form(doc, invitation))
        decline = submit_button(decline_form(doc, invitation))

        expect(entry).not_to be_nil
        expect([ accept, decline ]).to all(be_present)
        expect([ accept_form(doc, invitation), decline_form(doc, invitation) ].map { |form| form["method"].to_s.downcase }).to eq(%w[post post])
        expect(entry.at_css("form[action$='/invitations/#{invitation.id}/decline']")).not_to be_nil
        expect(accessible_name(doc, accept)).to match(/\AAccepter/)
        expect(accessible_name(doc, decline)).to match(/\ARefuser/)
        [ accept, decline ].each { |button| expect(name_and_description(doc, button)).to include(invitation.party.name) }
      end
    end

    it "makes the player a player of the table on acceptance and redirects to the creation of his sheet" do
      accept_from_screen(to_brume)

      expect(response).to redirect_to(character_creation_path(brume))
      expect(brume.reload.role_of(player)).to eq(player_role)
      expect(to_brume.reload.state).to eq(state_key(/accepted|acceptee/))
    end

    it "announces the acceptance on the next page with a message from fr.yml" do
      accept_from_screen(to_brume)
      doc = landed_doc

      expect(response).to have_http_status(:ok)
      expect(new_announcements(doc, character_creation_path(brume))).not_to be_empty
    end

    it "comes back to the screen on refusal, announces it, creates no membership and declines the invitation" do
      decline_from_screen(to_verger)

      expect(response).to redirect_to(JoinPartyScreenHelpers::SCREEN_PATH)
      doc = landed_doc
      expect(new_announcements(doc, JoinPartyScreenHelpers::SCREEN_PATH)).not_to be_empty
      expect(verger.reload.role_of(player)).to be_nil
      expect(to_verger.reload.state).to eq(state_key(/declined|refusee/))
    end

    it "removes both invitations from the list, the accepted one and the declined one" do
      accept_from_screen(to_brume)
      decline_from_screen(to_verger)
      doc = screen_doc

      expect(listed_party_names(doc, [ to_brume, to_verger ])).to be_empty
      expect(plain_text(invitations_section(doc) || doc)).not_to include(brume.name, verger.name)
    end

    it "answers a forged acceptance of another account's invitation with 404 and creates nothing" do
      foreign = invite(create(:party, :ready, name: "La Table d'Autrui"), outsider, create(:user))

      expect { accept_from_screen(foreign) }.not_to change(PartyMembership, :count)
      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.state).to eq(state_key(/pending|en_attente/))
    end
  end

  describe "criterion 4: given a full or a closed table, when the player tries to join, " \
           "then the reason (table pleine, table fermée) is written next to the action" do
    before { sign_in_through_form(player) }

    def refused_acceptance(invitation)
      accept_from_screen(invitation)
      expect(response.status).to satisfy("not a server error") { |status| status < 500 }
      landed_doc
    end

    { "a full table" => :party_full, "a closed table" => :party_closed }.each do |label, reason|
      it "writes the reason of #{label} inside the entry of the invitation, announced, and keeps it pending" do
        reason == :party_full ? fill_party_with_players(brume) : brume.close
        message = I18n.t("party_invitations.errors.#{reason}", locale: :fr, raise: true)
        doc = refused_acceptance(to_brume)
        entry = invitation_entry(doc, to_brume)

        expect(code_input(doc)).not_to be_nil, "the answer is not the screen « Rejoindre une partie »"
        expect(entry).not_to be_nil, "the invitation is no longer listed"
        expect(plain_text(entry)).to include(message)
        expect(announced?(doc, message)).to be(true)
        expect(to_brume.reload.state).to eq(state_key(/pending|en_attente/))
        expect(brume.reload.role_of(player)).to be_nil
      end
    end
  end
end
