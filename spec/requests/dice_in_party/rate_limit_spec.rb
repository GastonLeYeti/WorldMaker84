require "rails_helper"
require "json"

# Acceptance (dice in the party, server side, criterion 2): both creation
# actions (virtual roll and physical entry) accept 20 rolls per minute and per
# account (Rails `rate_limit`, counters in the test cache); the 21st answers
# 429 with a message of config/locales/fr.yml, saves nothing and broadcasts
# nothing. Another account, or the next minute, is not affected.
RSpec.describe "Dice roll rate limit", :dice_roll_action, type: :request do
  include AccountsHelpers

  LIMIT = 20

  let(:party) { create(:party, :ready) }
  let!(:player) { player_of_party(party) }
  let!(:fellow) { player_of_party(party) }

  around { |example| with_forgery_protection { example.run } }

  before do
    Rails.cache.clear
    script_dice(*Array.new(400, 7))
    sign_in_through_form(player)
  end

  after { Rails.cache.clear }

  def french_texts
    I18n.backend.send(:init_translations) unless I18n.backend.initialized?
    collect = ->(node) { node.is_a?(Hash) ? node.values.flat_map(&collect) : (node.is_a?(String) ? [ node ] : []) }
    collect.call(I18n.backend.send(:translations).fetch(:fr)).to_set
  end

  {
    "virtual roll" => [ :roll_path, -> { virtual_body } ],
    "physical entry" => [ :physical_roll_path, -> { physical_body(dice: [ [ 20, 14 ] ]) } ]
  }.each do |label, (path_helper, body)|
    describe "a #{label}" do
      let(:path) { public_send(path_helper, party) }
      let(:payload) { instance_exec(&body) }

      def roll_times(count, path, payload)
        count.times { post_roll(path, payload, clear: false) }
      end

      it "accepts 20 rolls in a minute" do
        roll_times(LIMIT, path, payload)

        expect(response).to have_http_status(:created)
        expect(DiceRoll.count).to eq(LIMIT)
      end

      it "answers 429 with a French message of fr.yml to the 21st, saved and broadcast nowhere" do
        roll_times(LIMIT, path, payload)
        clear_broadcasts
        post_roll(path, payload)

        expect(response).to have_http_status(:too_many_requests)
        expect(json_body["errors"]).to be_a(Array).and(be_present)
        json_body["errors"].each { |message| expect(french_texts).to include(message) }
        expect(DiceRoll.count).to eq(LIMIT)
        expect(all_broadcasts).to be_empty
      end

      it "draws no die for a refused roll" do
        roll_times(LIMIT, path, payload)
        expect(SecureRandom).not_to receive(:rand)
        expect(Rules::Dice).not_to receive(:roll) if label == "virtual roll"
        post_roll(path, payload)

        expect(response).to have_http_status(:too_many_requests)
      end

      it "does not limit another account" do
        roll_times(LIMIT, path, payload)
        reset!
        sign_in_through_form(fellow)
        post_roll(path, payload)

        expect(response).to have_http_status(:created)
      end

      it "accepts rolls again a minute later" do
        travel_to(Time.utc(2026, 12, 5, 20, 0, 0)) do
          roll_times(LIMIT, path, payload)
          post_roll(path, payload)
          expect(response).to have_http_status(:too_many_requests)
        end
        travel_to(Time.utc(2026, 12, 5, 20, 1, 5)) do
          post_roll(path, payload)
          expect(response).to have_http_status(:created)
        end
      end
    end
  end
end
