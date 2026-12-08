require "rails_helper"

# Acceptance (ticket "Statut de génération d'une partie"): the three
# generation statuses, set by the server only.
RSpec.describe "Party generation status", type: :party_generation_status do
  describe "the three statuses (criterion: out-of-list values are refused)" do
    it "offers exactly the statuses generating, ready and failed" do
      expect(Party.statuses.keys.size).to eq(3)
      PartyGenerationStatusHelpers::STATUS_PATTERNS.each_key do |name|
        expect(status_key(name)).not_to be_nil, "no enum key for the #{name} status"
      end
    end

    it "refuses a status outside the three values through the model and keeps the previous one" do
      party = create_party_with_status(:ready)

      [ "closed", "finished", "", nil ].each do |value|
        expect(refused_by_model? { party.update(status: value) }).to be(true), "accepted #{value.inspect}"
        expect(party.reload.status).to eq(status_key(:ready))
      end
    end

    it "refuses a status outside the three values directly in the database (SQL) and keeps the previous one" do
      party = create_party_with_status(:ready)
      before = stored_status_of(party)

      out_of_list_stored_values.each do |value|
        expect { update_status_sql(party, value) }.to raise_error(ActiveRecord::StatementInvalid),
                                                       "the database accepted #{value.inspect}"
        expect(stored_status_of(party)).to eq(before)
      end
    end

    it "refuses an empty status in the database" do
      party = create_party_with_status(:generating)

      expect { update_status_sql(party, nil) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "the status is never a request parameter (criterion: server only)" do
    let(:controllers_source) { Dir[Rails.root.join("app/controllers/**/*.rb").to_s].to_h { |f| [ f, File.read(f) ] } }

    it "is never in a strong-parameters whitelist of any controller" do
      offenders = controllers_source.select do |_file, source|
        source.scan(/\.(?:permit|expect)\((.*?)\)\s*$/m).flatten.any? { |args| args.match?(/:status\b|\bstatus:/) }
      end

      expect(offenders.keys).to be_empty, "status whitelisted in #{offenders.keys.join(', ')}"
    end

    it "is ignored by a party route built on the app whitelist, whatever the status parameter says" do
      party = create_party_with_status(:generating)
      probe = Class.new(ActionController::Parameters)
      params = probe.new(party: { name: "Renamed", status: status_key(:ready) })

      permitted = params.require(:party).permit(*Party.respond_to?(:permitted_attributes) ? Party.permitted_attributes : [ :name ])

      party.update!(permitted)
      expect(party.reload.status).to eq(status_key(:generating))
    end

    it "lets the server change the status (the only writer)" do
      party = create_party_with_status(:generating)

      party.update!(status: status_key(:ready))

      expect(party.reload.status).to eq(status_key(:ready))
    end
  end

  describe "the default status (criterion: a new party is generating)" do
    it "reads generating from the database for a party created without a status" do
      party = FactoryBot.create(:party, name: "Fresh table")

      expect(stored_status_of(party).to_s).to eq(stored_status(status_key(:generating)).to_s)
      expect(party.reload.status).to eq(status_key(:generating))
    end

    it "has a default at the database level" do
      expect(status_column.default.to_s).to eq(stored_status(status_key(:generating)).to_s)
    end
  end

  describe "the scopes (criterion: each scope returns exactly its party)" do
    it "returns exactly one party per scope among three parties" do
      generating = create_party_with_status(:generating)
      ready = create_party_with_status(:ready)
      failed = create_party_with_status(:failed)

      expect(Party.public_send(status_key(:generating))).to contain_exactly(generating)
      expect(Party.public_send(status_key(:ready))).to contain_exactly(ready)
      expect(Party.public_send(status_key(:failed))).to contain_exactly(failed)
    end

    it "keeps the statuses mutually exclusive on the party itself" do
      party = create_party_with_status(:ready)

      expect(party.public_send(:"#{status_key(:ready)}?")).to be(true)
      expect(party.public_send(:"#{status_key(:generating)}?")).to be(false)
      expect(party.public_send(:"#{status_key(:failed)}?")).to be(false)
    end
  end

  describe "the factories (criterion: a party in each of the three statuses)" do
    it "builds a party in each status through traits" do
      expect(FactoryBot.create(:party, :generating).status).to eq(status_key(:generating))
      expect(FactoryBot.create(:party, :ready).status).to eq(status_key(:ready))
      expect(FactoryBot.create(:party, :failed).status).to eq(status_key(:failed))
    end
  end

  describe "the display labels (criterion: French labels from fr.yml)" do
    let(:labels) do
      I18n.t(".", locale: :fr, default: nil)
      translations = I18n.backend.send(:translations).fetch(:fr, {})
      flat = {}
      walk = lambda do |node, path|
        node.is_a?(Hash) ? node.each { |k, v| walk.call(v, path + [ k ]) } : flat[path.join(".")] = node
      end
      walk.call(translations, [])
      flat
    end

    it "has the French label of each status under a parties namespace of config/locales/fr.yml" do
      PartyGenerationStatusHelpers::EXPECTED_LABELS.each do |name, label|
        key = status_key(name)
        matching = labels.select { |path, value| value == label && path.match?(/(parties|party|activerecord)/) && path.end_with?(".#{key}") }
        expect(matching).not_to be_empty, "no fr label #{label.inspect} for status #{key} under a party namespace"
      end
    end

    it "never leaves a status label missing in French" do
      PartyGenerationStatusHelpers::EXPECTED_LABELS.each_key do |name|
        key = status_key(name)
        expect(labels.keys.grep(/#{key}\z/).grep(/(parties|party|activerecord)/)).not_to be_empty
      end
    end
  end
end
