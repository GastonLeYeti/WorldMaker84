require "rails_helper"

# Acceptance specs for Trello lTY5i8LM (screen "Rejoindre une partie"), code
# entry: criteria 1 and 4 (too many entries), and the next step after a valid
# code. A full or a closed party gets the very same « code invalide » as an
# unknown code (client decision of 27/10/2026, docs/securite.md): the screen
# never tells whether a party exists.
# Contract: spec/support/join_party_screen_helpers.rb.
RSpec.describe "Join party screen: code entry", type: :request do
  include_context "écran Rejoindre une partie"

  let!(:game_master) { gm_of(brume) }
  let!(:valid_code) { issue_code_for(brume, game_master) }
  let(:hints) { [ brume.name, brume.universe.name, game_master.pseudo, game_master.readable_id ] }

  before { sign_in_through_form(player) }

  # Page landed on after entering +entered+ through the screen.
  def refusal_page(entered)
    submit_code(entered)
    expect(response.status).to satisfy("not a server error") { |status| status < 500 }
    landed_doc
  end

  describe "criterion 1: given an unknown, revoked or outdated code, when the player submits it, " \
           "then the same message « code invalide » is shown in the three cases, without party name " \
           "nor hint of its existence" do
    let!(:revoked_code) do
      issue_code_for(verger, gm_of(verger)).tap { |code| PartyInvitation.find_by(code: code).update!(state: :revoked) }
    end
    let!(:outdated_code) { valid_code.tap { issue_code_for(brume, game_master) } }

    def refusal_cases = { unknown: "ZZZZ9999QQQQ", revoked: revoked_code, outdated: outdated_code }

    it "shows the screen again with « #{I18n.t('party_code.errors.invalid', locale: :fr)} » next to the code field, in each case" do
      refusal_cases.each do |label, entered|
        doc = refusal_page(entered)

        expect(code_input(doc)).not_to be_nil, "no code field on the page answered to the #{label} code"
        expect(plain_text(code_group(doc))).to include(invalid_code_message), "no message next to the field (#{label} code)"
        expect(announced?(doc, invalid_code_message, field: code_input(doc))).to be(true), "message not announced (#{label} code)"
      end
    end

    it "answers the three cases with the same status and the same page" do
      answers = refusal_cases.map do |_label, entered|
        doc = refusal_page(entered)
        [ response.status, comparable_main(doc, entered) ]
      end

      expect(answers.uniq.size).to eq(1)
    end

    it "never names the party, its universe nor its game master on the refusal page" do
      parties = { revoked: verger, outdated: brume }
      parties.each do |label, party|
        doc = refusal_page(refusal_cases.fetch(label))
        gm = party.party_memberships.find_by(role: gm_role).user
        [ party.name, party.universe.name, gm.pseudo, gm.readable_id ].each do |hint|
          expect(plain_text(doc)).not_to include(hint), "#{label} code: the page reveals « #{hint} »"
        end
      end
    end

    it "creates no membership" do
      expect { refusal_cases.each_value { |entered| refusal_page(entered) } }.not_to change(PartyMembership, :count)
    end
  end

  describe "criterion 1 with the uniform answer: a full or a closed party gets the same « code invalide » as an unknown code" do
    def unknown_answer
      doc = refusal_page("ZZZZ9999QQQQ")
      [ response.status, comparable_main(doc, "ZZZZ9999QQQQ") ]
    end

    it "answers a full party exactly like an unknown code, without « pleine » nor its name" do
      fill_party(brume, PartyMembership::MAX_PLAYERS)
      expected = unknown_answer
      doc = refusal_page(valid_code)

      expect([ response.status, comparable_main(doc, valid_code) ]).to eq(expected)
      expect(plain_text(doc)).not_to match(/pleine|complète/i)
      hints.each { |hint| expect(plain_text(doc)).not_to include(hint) }
      expect(membership_of(brume, player)).to be_nil
    end

    it "answers a closed party exactly like an unknown code, without « fermée » nor its name" do
      expected = unknown_answer
      brume.close
      doc = refusal_page(valid_code)

      expect([ response.status, comparable_main(doc, valid_code) ]).to eq(expected)
      expect(plain_text(doc)).not_to match(/fermée|terminée/i)
      hints.each { |hint| expect(plain_text(doc)).not_to include(hint) }
      expect(membership_of(brume, player)).to be_nil
    end
  end

  describe "criterion 4: given too many code entries, when the player tries to join, " \
           "then the reason « trop de tentatives » is written next to the action" do
    def eleven_entries
      10.times { submit_code("ZZZZ9999QQQQ") }
      submit_code(valid_code)
    end

    it "answers the 11th entry within 3 minutes with 429 and the screen" do
      eleven_entries

      expect(response).to have_http_status(:too_many_requests)
      expect(code_input(Nokogiri::HTML5(response.body))).not_to be_nil
    end

    it "writes « trop de tentatives » next to the code field, announced, from fr.yml" do
      eleven_entries
      doc = Nokogiri::HTML5(response.body)
      group = code_group(doc)

      expect(group).not_to be_nil
      message = group.xpath(".//text()").map { |node| node.text.squish }.find { |text| text.match?(/trop de tentatives/i) }
      expect(message).to be_present
      expect(locale_values.any? { |value| value.include?(message) }).to be(true), "« #{message} » is not in fr.yml"
      expect(announced?(doc, message, field: code_input(doc))).to be(true)
    end

    it "creates no membership, even for the valid code of the 11th entry" do
      eleven_entries

      expect(membership_of(brume, player)).to be_nil
    end
  end

  describe "after a valid code: the player is sent to the next step, the creation of his sheet" do
    it "makes him a player of the party and redirects to the creation of the sheet of that party" do
      submit_code(valid_code)

      expect(response).to redirect_to(character_creation_path(brume))
      expect(brume.reload.role_of(player)).to eq(player_role)
    end

    it "announces the joining on the next page with a message from fr.yml" do
      submit_code(valid_code)
      doc = landed_doc

      expect(response).to have_http_status(:ok)
      expect(new_announcements(doc, character_creation_path(brume))).not_to be_empty
    end

    it "never shows the code in the URL of the next step" do
      submit_code(valid_code)

      expect(response.location.to_s).not_to include(valid_code)
    end
  end

  describe "the code form of the screen" do
    it "posts the code in the body to POST /parties/join, never through a GET form nor a URL" do
      open_join_screen
      doc = Nokogiri::HTML5(response.body)
      form = code_form(doc)

      expect(form).not_to be_nil
      expect(form["method"].to_s.downcase).to eq("post")
      expect(URI(form["action"].to_s).path).to eq(JoinPartyScreenHelpers::CODE_JOIN_PATH)
      expect(form["action"].to_s).not_to include("?")
      expect(doc.css("form").select { |node| node["method"].to_s.downcase != "post" && node.at_css("input[name='code']") }).to be_empty
    end
  end
end
