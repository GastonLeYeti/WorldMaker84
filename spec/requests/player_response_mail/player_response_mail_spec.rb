require "rails_helper"

# Acceptance (e-mail to the game master when a player answers), through the
# two entry points that reach AttendanceAnswer.record: the answer from the
# application and the e-mail link. Criteria 1 (nothing written, nothing sent),
# 2 (category off, other settings untouched), 3 (content and headers),
# 4 (one e-mail per recorded answer, none for a consumed token, asynchronous).
RSpec.describe "E-mail to the game master when a player answers a session", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers
  include PlayerResponseMailHelpers

  around { |example| with_forgery_protection { example.run } }
  before { travel_to now }
  after { travel_back }

  let(:party) { create(:party) }
  let(:gm) { create(:user, pseudo: "Maelis") }
  let(:j1) { create(:party_membership, :player, party: party, user: create(:user, pseudo: "Elandra")) }
  let(:j2) { create(:party_membership, :player, party: party, user: create(:user, pseudo: "Torvald")) }
  let(:other_location) { GameSession.locations.keys.find { |key| key.match?(/other|autre/) } }
  let(:game_session) do
    create(:party_membership, :game_master, party: party, user: gm)
    new_game_session(party: party, author: gm, location: other_location, location_details: "Taverne du Dragon vert")
  end

  before do
    game_session
    j1
    j2
    ActionMailer::Base.deliveries.clear
  end

  def answer_from_app(member, status)
    sign_in_as(member.user)
    answer(game_session, status)
  end

  describe "criterion 1: refused answers send nothing" do
    before do
      answer_from_app(j1, status_key(:present))
      perform_enqueued_jobs
      ActionMailer::Base.deliveries.clear
      clear_enqueued_jobs
    end

    it "sends nothing when J1 sends the same \"présent\" status again from the application" do
      expect { answer(game_session, status_key(:present)) }.not_to(change { attendance_rows })

      expect(delivered_to(gm)).to be_empty
    end

    it "sends nothing for an invalid status from the application" do
      expect { answer(game_session, "unlisted") }.not_to(change { attendance_rows })

      expect(response).to have_http_status(:unprocessable_content)
      expect(delivered_to(gm)).to be_empty
    end

    it "sends nothing when J1 answers after the start of S" do
      travel_to(starts_at + 1.minute)

      expect { answer(game_session, status_key(:absent)) }.not_to(change { attendance_rows })
      expect(response).to have_http_status(:unprocessable_content)
      expect(delivered_to(gm)).to be_empty
    end
  end

  describe "criterion 2: the game master turned off \"réponse d'un joueur\"" do
    before { disable_category(gm, :player_response) }

    it "records the answer, sends nothing to the game master and leaves his other settings unchanged" do
      settings = -> { NotificationPreference.where(user_id: gm.id).order(:category).pluck(:category, :enabled) }
      before_settings = settings.call

      answer_from_app(j1, status_key(:present))

      expect(response).to have_http_status(:success)
      expect(status_of(game_session, j1)).to eq(status_key(:present))
      expect(delivered_to(gm)).to be_empty
      expect(settings.call).to eq(before_settings)
      expect(gm.reload.notification_enabled?(:sessions)).to be(true)
      expect(gm.notification_enabled?(:reminder_24h)).to be(true)
      expect(gm.notification_enabled?(:player_response)).to be(false)
    end
  end

  describe "criterion 3: the message received by the game master (category on by default)" do
    let(:mail) do
      answer_from_app(j1, status_key(:maybe))
      mails = delivered_to(gm)
      expect(mails.size).to eq(1)
      mails.first
    end

    it "comes from the service address, without Reply-To, to the game master only" do
      expect(mail.from).to eq([ Mail::Address.new(Devise.mailer_sender).address ])
      expect(mail.to).to eq([ gm.email ])
      expect(mail.cc.to_a + mail.bcc.to_a).to be_empty
      expect(mail.reply_to).to be_blank
      expect(mail.header["Reply-To"]).to be_nil
    end

    it "has an HTML part and a plain text part" do
      expect(mail.html_part).not_to be_nil
      expect(mail.text_part).not_to be_nil
    end

    it "contains the address of neither J1 nor J2, in headers or body" do
      [ j1.user.email, j2.user.email ].each { |address| expect(whole_of(mail)).not_to include(address) }
    end

    it "contains no answer link and no token" do
      tokens_before = GameSessionResponseToken.count
      body = whole_of(mail)

      expect(body).not_to include("/seances/reponse")
      expect(Nokogiri::HTML(html_of(mail)).css("a[href*='seances']")).to be_empty
      expect(body).not_to match(/token=|jeton/i)
      expect(GameSessionResponseToken.count).to eq(tokens_before)
    end

    it "shows the pseudo of J1, his answer, the date in UTC and the location, in both parts" do
      [ html_of(mail), text_of(mail) ].each do |part|
        text = Nokogiri::HTML(part).text.squish
        expect(text).to include("Elandra")
        expect(text).to match(/peut-être/i)
        expect(text).to include("18:00", "UTC", "2026")
        expect(text).to include("Taverne du Dragon vert")
        expect(text).not_to include("Torvald")
      end
    end
  end

  describe "criterion 4: application, then link with another status, then replay of the link" do
    it "delivers exactly one e-mail per recorded answer, none for the consumed token, each outside the request" do
      token = issue_token(game_session, j1, status_key(:absent))

      answer_from_app(j1, status_key(:present))
      expect(response).to have_http_status(:success)
      expect(deliveries).to be_empty
      expect(mail_jobs.size).to eq(1)
      expect(delivered_to(gm).size).to eq(1)

      follow_link(token)
      expect(status_of(game_session, j1)).to eq(status_key(:absent))
      expect(mails_to(gm).size).to eq(1)
      expect(mail_jobs.size).to eq(1)
      expect(delivered_to(gm).size).to eq(2)

      follow_link(token)
      expect(mail_jobs).to be_empty
      expect(delivered_to(gm).size).to eq(2)
      expect(status_of(game_session, j1)).to eq(status_key(:absent))
    end
  end
end
