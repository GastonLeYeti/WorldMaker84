require "rails_helper"

# Defense in depth: even if revoking the link failed when the party was closed
# (closed_at written, link left unrevoked), the link is refused everywhere,
# exactly like an unknown one.
RSpec.describe "Unrevoked TV link of a closed party", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include PartyClosingHelpers
  include ActionCable::Channel::TestCase::Behavior

  before { self.class.tests TvChannel }

  let(:party) { create(:party, :ready, name: "Les Brumes d'Ys") }
  let(:gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  let!(:opened) { open_link(party, gm) }
  let!(:link) { TvLink.find_by!(party_id: party.id, revoked_at: nil) }
  let(:secret) { secret_of(opened["url"]) }

  # Closes the party without the cut, as if the cut had failed.
  before { close_directly(party) }

  it "keeps the link unrevoked, which is the case under test" do
    expect(link.reload.revoked_at).to be_nil
  end

  it "is not usable in the model" do
    expect(TvLink.usable).not_to include(link)
    expect(TvLink.find_usable_by_secret(secret)).to be_nil
  end

  it "gets the 404 of an unknown link on the page" do
    baseline = tv_get("2026-10-04-les-brumes-dys-#{random_secret}")

    response = tv_get(slug_of(opened["url"]))

    expect(response).to have_http_status(:not_found)
    expect(comparable_body(response)).to eq(comparable_body(baseline))
    expect(response.body).not_to match(/Brumes|Ys/)
  end

  it "rejects the cable subscription of the screen" do
    stub_connection current_user: nil, tv_link: link
    subscribe(party_id: party.id)

    expect(subscription).to be_rejected
  end
end

RSpec.describe "ApplicationCable::Connection with an unrevoked link of a closed party", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include PartyClosingHelpers
  include ActionCable::Connection::TestCase::Behavior

  before { self.class._connection_class = ApplicationCable::Connection }

  let(:party) { create(:party, :ready) }
  let(:gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  it "is rejected" do
    secret = secret_of(open_link(party, gm)["url"])
    close_directly(party)

    expect { connect "/cable", params: { tv_secret: secret } }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
  end
end
