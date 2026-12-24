require "rails_helper"

# Planning page: the texts of the cancellation popup reach only an account that
# leads a party (the popup itself is covered by PlanningIsland.gm.test.jsx).
RSpec.describe "Planning page: answer of the game master", type: :request do
  include PlanningReadHelpers

  let(:account) { create(:user) }

  def island_props
    sign_in_as(account)
    get "/planning"
    JSON.parse(Nokogiri::HTML(response.body).at_css('[data-island="planning"]')["data-island-props"])
  end

  it "gives a mere player nothing about cancelling a session, neither text nor action" do
    join_as_player(party_led_by(name: "La Marche des Neuf Portes"), account)

    expect(island_props).not_to have_key("gmLabels")
    expect(response.body).not_to match(/annul/i)
  end

  it "gives an account that leads a party the texts of the popup, from config/locales/fr.yml" do
    party_led_by(account, name: "Les Cendres de Valmorne")

    expect(island_props.fetch("gmLabels")).to eq(I18n.t("plannings.show.gm_labels").deep_stringify_keys)
  end
end
