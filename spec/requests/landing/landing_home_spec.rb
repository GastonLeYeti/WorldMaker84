require "rails_helper"

# The home page of the application: the same message as the public showcase around the real access card.
RSpec.describe "Home page of the application", type: :request do
  let(:doc) { Nokogiri::HTML(response.body) }

  before { get "/" }

  it "shows the headline and the lead of the showcase, from the locale files" do
    expect(doc.at_css("main h1").text.squish).to eq(I18n.t("home.show.headline"))
    expect(doc.at_css("main .sc-lead").text.squish).to eq(I18n.t("home.show.lead"))
  end

  it "presents the nine features as tiles, each leading to its section of the showcase" do
    tiles = doc.css("main .landing__tile")

    expect(tiles.size).to eq(9)
    expect(tiles.map { |tile| tile.at_css("a")["href"] }).to all(start_with(Rails.configuration.x.showcase_url))
    expect(tiles.map { |tile| tile.at_css("a").text.squish }).to eq(%w[Partie Univers Fiche PNJ Carte Dés Combat Écran\ TV Planning])
  end

  it "draws the scene of the table on a canvas and loads no 3D library" do
    expect(doc.css("main canvas[data-fog=final]").size).to eq(1)
    expect(doc.css("script[src]").map { |script| script["src"] }.join(" ")).not_to match(/three|dice/i)
  end

  it "keeps the access card next to the pitch" do
    expect(doc.css("main #acces [data-access-card]").size).to eq(1)
  end

  it "does not describe how the project is made" do
    expect(response.body).not_to match(/intelligence artificielle|\bIA\b/)
  end
end
