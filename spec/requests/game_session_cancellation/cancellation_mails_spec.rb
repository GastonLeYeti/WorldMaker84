require "rails_helper"

# Acceptance specs of "Séance annulée par le MJ : e-mail d'annulation aux joueurs".
#
# Contract asked of the developer (on top of the one described in
# spec/support/game_session_proposal_helpers.rb):
# - the deletion of an upcoming session by its game master
#   (`DELETE /parties/:party_id/game_sessions/:id`, unchanged access rules)
#   queues one cancellation e-mail per player of the party with `deliver_later`
#   (an ActionMailer::MailDeliveryJob, nothing delivered inside the request);
# - never to the game master, never to an account outside the party, never to a
#   player whose "sessions" notification category is turned off;
# - the content (party name, date and hour presented like the proposal e-mail,
#   i.e. `I18n.l(starts_at.utc, format: :session_start)`, location) is frozen at
#   the deletion: the e-mail is built after the session is gone from the database;
# - no answer link, no response token;
# - deleting a session whose start is past queues no e-mail.
# Every e-mail delivered after a deletion is a cancellation e-mail: the deletion
# sends nothing else.
RSpec.describe "Session cancelled by the game master: cancellation e-mail", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:players) { table[2] }
  let!(:stranger) { create(:user) }
  let!(:upcoming) do
    new_session(party, gm, starts_at: Time.utc(2026, 11, 7, 18, 0), location: "other",
                           location_details: "Taverne du Poney Fringant")
  end

  before { ActionMailer::Base.deliveries.clear }

  def delete_session(session)
    with_forgery_protection { send_json(:delete, member_path(session)) }
  end

  def delete_as_gm(session)
    login(gm)
    delete_session(session)
  end

  def all_text_of(mail)
    [ Nokogiri::HTML(body_of(mail)).text.squish, text_of(mail).squish ]
  end

  it "Given a GM, two players and a stranger, when the GM deletes an upcoming session, " \
     "then each of the two players gets exactly one cancellation e-mail, none to the GM nor to the stranger" do
    delete_as_gm(upcoming)
    expect(response).to have_http_status(:success)
    perform_enqueued_jobs

    expect(recipients).to match_array(players.map { |member| member.user.email })
    expect(recipients).not_to include(gm.email, stranger.email)
  end

  it "Given a player who turned the \"notification de séances\" category off and a player without any setting, " \
     "when the GM deletes an upcoming session, then the first gets no e-mail and the second gets one" do
    muted, kept = players
    create(:notification_preference, user: muted.user, category: NotificationPreference.categories.fetch("sessions"),
                                      enabled: false)

    delete_as_gm(upcoming)
    perform_enqueued_jobs

    expect(recipients).to eq([ kept.user.email ])
  end

  describe "a forged deletion request sent by a player of the party (not the GM)" do
    before do
      login(players.first.user)
      delete_session(upcoming)
    end

    it "does not delete the session" do
      expect(response).to have_http_status(:not_found)
      expect(GameSession.exists?(upcoming.id)).to be(true)
    end

    it "queues no cancellation e-mail" do
      expect(mail_jobs).to be_empty
      perform_enqueued_jobs
      expect(deliveries).to be_empty
    end
  end

  describe "the cancellation e-mail received by a player" do
    let(:mails) { delete_as_gm(upcoming).then { perform_enqueued_jobs }.then { deliveries.to_a } }

    it "comes from the service address, with one recipient, no Cc/Bcc and no Reply-To" do
      expect(mails.size).to eq(2)
      mails.each do |mail|
        expect(mail.from).to eq([ Mail::Address.new(Devise.mailer_sender).address ])
        expect(mail.to.size).to eq(1)
        expect(mail.cc.to_a + mail.bcc.to_a).to be_empty
        expect(mail.reply_to).to be_blank
        expect(mail.html_part).to be_present
        expect(mail.text_part).to be_present
      end
    end

    it "contains the e-mail address of no other member, in its headers nor in its HTML and plain text parts" do
      expect(mails.size).to eq(2)
      everyone = players.map { |member| member.user.email } + [ gm.email, stranger.email ]
      mails.each do |mail|
        (everyone - mail.to).each do |address|
          expect(mail.header.to_s + body_of(mail) + text_of(mail)).not_to include(address)
        end
      end
    end

    it "contains no attendance answer link and issues no response token" do
      tokens_before = GameSessionResponseToken.count
      expect(mails.size).to eq(2)
      mails.each do |mail|
        expect(body_of(mail)).not_to include("/seances/reponse")
        expect(text_of(mail)).not_to include("/seances/reponse")
        expect(body_of(mail)).not_to match(GameSessionProposalHelpers::LINK_PATTERN)
        expect(text_of(mail)).not_to match(GameSessionProposalHelpers::LINK_PATTERN)
      end
      expect(GameSessionResponseToken.count).to eq(tokens_before)
    end
  end

  it "Given a session whose start is past, when the GM deletes it, then no cancellation e-mail is queued" do
    past = new_session(party, gm, starts_at: now - 2.hours)

    delete_as_gm(past)

    expect(response).to have_http_status(:success)
    expect(GameSession.exists?(past.id)).to be(false)
    expect(mail_jobs).to be_empty
    perform_enqueued_jobs
    expect(deliveries).to be_empty
  end

  describe "an upcoming session deleted by the GM (gone from the database)" do
    before { delete_as_gm(upcoming) }

    it "sends no e-mail inside the deletion request: the e-mails are queued" do
      expect(response).to have_http_status(:success)
      expect(GameSession.exists?(upcoming.id)).to be(false)
      expect(deliveries).to be_empty
      expect(mail_jobs.size).to eq(2)
    end

    it "delivers, once the queued jobs run, an e-mail with the party name, the date and hour of the session " \
       "and its location" do
      perform_enqueued_jobs

      expect(deliveries.size).to eq(2)
      start = I18n.l(Time.utc(2026, 11, 7, 18, 0), format: :session_start).squish
      deliveries.each do |mail|
        all_text_of(mail).each do |text|
          expect(text).to include(party.name.squish)
          expect(text).to include(start)
          expect(text).to include("Taverne du Poney Fringant")
        end
      end
    end
  end
end
