require "rails_helper"

# Acceptance (ticket "Lien du mode TV"): the secret (length, hashed storage,
# no leak in the logs) and the single active link per party.
RSpec.describe "TV link secret and uniqueness", type: :request do
  include AccountsHelpers
  include TvLinkHelpers

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:other_party) { create(:party) }
  let(:gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  def log_size = File.size(Rails.root.join("log/test.log"))

  def log_since(offset)
    File.open(Rails.root.join("log/test.log")) { |file| file.seek(offset) && file.read.to_s }
  end

  describe "the secret handed to the game master" do
    it "has at least 32 alphanumeric characters" do
      secret = secret_of(open_link(party, gm)["url"])

      expect(secret).to match(/\A[A-Za-z0-9]{32,}\z/)
    end

    it "has no link with the party name or the decorative date" do
      opened = open_link(party, gm)
      secret = secret_of(opened["url"])

      expect(secret.downcase).not_to include("brumes")
      expect(secret).not_to include(Time.current.strftime("%Y%m%d"))
      expect(slug_of(opened["url"])).to match(/\A\d{4}-\d{2}-\d{2}-/)
    end

    it "differs between two successive links" do
      first = secret_of(open_link(party, gm)["url"])
      session = open_session
      login(session, gm)
      regenerated = JSON.parse(api(session, :post, "#{link_path(party)}/regenerate").body)

      expect(secret_of(regenerated["url"])).not_to eq(first)
    end

    it "is never the same for two tables" do
      create(:party_membership, :game_master, party: other_party, user: gm)

      expect(secret_of(open_link(party, gm)["url"])).not_to eq(secret_of(open_link(other_party, gm)["url"]))
    end
  end

  describe "storage (only a digest is kept)" do
    it "stores a digest, never the secret, in the link row" do
      secret = secret_of(open_link(party, gm)["url"])
      row = TvLink.find_by!(party_id: party.id)

      expect(row.secret_digest).to be_present
      expect(row.secret_digest).not_to include(secret)
      expect(row.attributes.values.map(&:to_s).join(" ")).not_to include(secret)
    end

    it "keeps the secret out of every table of the database" do
      secret = secret_of(open_link(party, gm)["url"])
      connection = ActiveRecord::Base.connection

      leaking = connection.tables.select do |table|
        connection.select_value("SELECT count(*) FROM #{connection.quote_table_name(table)} t WHERE t::text LIKE #{connection.quote("%#{secret}%")}").to_i.positive?
      end

      expect(leaking).to be_empty
    end

    it "keeps the secret out of the logs written while creating the link" do
      offset = log_size
      secret = secret_of(open_link(party, gm)["url"])

      expect(log_since(offset)).not_to include(secret)
    end

    it "looks the link up through a digest, with a constant-time comparison" do
      sources = Dir[Rails.root.join("app/**/*.rb").to_s].map { |file| File.read(file) }.join("\n")

      expect(sources).to match(/secure_compare|fixed_length_secure_compare|Digest::|OpenSSL::|has_secure_token|BCrypt/)
    end
  end

  describe "a single active link per party" do
    let!(:opened) { open_link(party, gm) }

    def insert_link_sql(party_id:, revoked:)
      connection = ActiveRecord::Base.connection
      revoked_sql = revoked ? "NOW()" : "NULL"
      connection.execute(<<~SQL.squish)
        INSERT INTO tv_links (party_id, secret_digest, expires_at, revoked_at, created_at, updated_at)
        VALUES (#{connection.quote(party_id)}, 'manual-digest', NOW() + interval '12 hours', #{revoked_sql}, NOW(), NOW())
      SQL
    end

    it "refuses in the database a second link left active for the same party" do
      # A savepoint keeps the example transaction usable after the refused INSERT.
      expect do
        ActiveRecord::Base.transaction(requires_new: true) { insert_link_sql(party_id: party.id, revoked: false) }
      end.to raise_error(ActiveRecord::StatementInvalid)
      expect(active_links(party).count).to eq(1)
    end

    it "accepts in the database a revoked link next to the active one" do
      expect { insert_link_sql(party_id: party.id, revoked: true) }.not_to raise_error
    end

    it "keeps one active link after each regeneration" do
      session = open_session
      login(session, gm)

      3.times { api(session, :post, "#{link_path(party)}/regenerate") }

      expect(active_links(party).count).to eq(1)
    end

    it "keeps one active link when the game master opens again without cutting" do
      session = open_session
      login(session, gm)

      api(session, :post, link_path(party))

      expect(active_links(party).count).to eq(1)
      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:not_found)
    end

    it "leaves the other tables links alone when one is regenerated" do
      create(:party_membership, :game_master, party: other_party, user: gm)
      other = open_link(other_party, gm)
      session = open_session
      login(session, gm)

      api(session, :post, "#{link_path(party)}/regenerate")

      expect(tv_get(slug_of(other["url"]))).to have_http_status(:ok)
    end

    it "gives access to the party of the link only" do
      create(:party_membership, :game_master, party: other_party, user: gm)
      open_link(other_party, gm)

      expect(active_links(party).pluck(:party_id).uniq).to eq([ party.id ])
      expect(TvLink.where(party_id: other_party.id).count).to eq(1)
    end
  end
end
