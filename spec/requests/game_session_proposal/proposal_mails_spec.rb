require "rails_helper"

# Acceptance, criteria 4 and 5: the proposal stores the date in UTC, queues the
# e-mails (asynchronous) for the players who kept the "notification de séances"
# category, never for the game master; the e-mail comes from the service address,
# has one recipient, no Reply-To, no other member's address, exactly two answer
# links with distinct tokens per recipient.
RSpec.describe "Session proposal: e-mails to the players", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record, token and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 3) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:players) { table[2] }
  let(:muted) { players[2] }
  let(:notified) { players.first(2) }

  before do
    create(:notification_preference, user: muted.user, category: NotificationPreference.categories.fetch("sessions"), enabled: false)
    ActionMailer::Base.deliveries.clear
    login(gm)
  end

  def propose = with_forgery_protection { send_json(:post, collection_path(party), params: proposal) }

  it "stores the date in UTC and sends nothing inside the request" do
    propose

    expect(response).to have_http_status(:success)
    expect(GameSession.sole.starts_at.utc).to eq(Time.utc(2026, 11, 7, 18, 0))
    expect(deliveries).to be_empty
    expect(mail_jobs).not_to be_empty
  end

  it "delivers exactly one e-mail to each player with the category, none to the muted player nor to the game master" do
    propose
    perform_enqueued_jobs

    expect(recipients).to match_array(notified.map { |member| member.user.email })
    expect(recipients).not_to include(muted.user.email, gm.email)
  end

  describe "the delivered messages" do
    let(:mails) { propose.then { perform_enqueued_jobs }.then { deliveries.to_a } }
    let(:mail_of) { ->(member) { mails.find { |mail| mail.to == [ member.user.email ] } } }

    it "come from the service address, with one recipient and no Reply-To" do
      expect(mails.size).to eq(2)
      mails.each do |mail|
        expect(mail.from).to eq([ Mail::Address.new(Devise.mailer_sender).address ])
        expect(mail.to.size).to eq(1)
        expect(mail.cc.to_a + mail.bcc.to_a).to be_empty
        expect(mail.reply_to).to be_blank
      end
    end

    it "contain the address of no other member" do
      others = (players + [ create(:party_membership, :player, party: party) ]).map { |member| member.user.email } + [ gm.email ]
      mails.each do |mail|
        mine = mail.to.first
        (others - [ mine ]).each { |address| expect(mail.to_s + body_of(mail) + text_of(mail)).not_to include(address) }
      end
    end

    it "contain exactly two answer links, \"Je serai là\" and \"Je ne peux pas\", and no \"peut-être\" link" do
      mails.each do |mail|
        anchors = Nokogiri::HTML(body_of(mail)).css("a[href]").select { |link| link["href"].match?(GameSessionProposalHelpers::LINK_PATTERN) }
        expect(anchors.map { |link| link.text.squish }).to contain_exactly("Je serai là", "Je ne peux pas")
        expect(anchors.map { |link| link["href"][GameSessionProposalHelpers::LINK_PATTERN, 1] }.uniq.size).to eq(2)
        expect(Nokogiri::HTML(body_of(mail)).css("a").map(&:text).join(" ")).not_to match(/peut-être/i)
        expect(text_of(mail).scan(GameSessionProposalHelpers::LINK_PATTERN).flatten.uniq.size).to eq(2)
      end
    end

    it "carry a token that records the answer of its label, for its recipient only" do
      mail = mail_of.call(players.first)
      expect(mail).not_to be_nil
      links = Nokogiri::HTML(body_of(mail)).css("a[href]").select { |link| link["href"].match?(GameSessionProposalHelpers::LINK_PATTERN) }
      statuses = links.to_h { |link| [ link.text.squish, usable_status(link["href"][GameSessionProposalHelpers::LINK_PATTERN, 1]) ] }

      expect(statuses).to eq("Je serai là" => GameSessionResponseToken.statuses.fetch("present"),
                             "Je ne peux pas" => GameSessionResponseToken.statuses.fetch("absent"))
      expect(GameSessionResponseToken.where(party_membership_id: players.first.id).count).to eq(2)
    end

    it "do not share any token between two players" do
      all = mails.flat_map { |mail| tokens_of(mail) }

      expect(all.size).to eq(4)
      expect(all.uniq.size).to eq(4)
    end
  end
end
