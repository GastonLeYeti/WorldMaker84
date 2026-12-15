require "rails_helper"
require "open3"
require "tmpdir"

# The public showcase is assembled by bin/site from site/ and the shared files of the application.
# The assembled directory must stand alone: it is what GitHub Pages publishes.
RSpec.describe "bin/site build", type: :model do
  BUILD_DIR = Rails.root.join("tmp/site_spec")

  def run_site(*args)
    Open3.capture2e(Rails.root.join("bin/site").to_s, *args, chdir: Rails.root.to_s)
  end

  before(:all) do
    FileUtils.rm_rf(BUILD_DIR)
    @output, @status = Open3.capture2e(Rails.root.join("bin/site").to_s, "build", BUILD_DIR.to_s, chdir: Rails.root.to_s)
  end

  after(:all) { FileUtils.rm_rf(BUILD_DIR) }

  it "builds the site" do
    expect(@status).to be_success, @output
  end

  it "assembles the pages, the shared design files, the scene and the dice bundle" do
    %w[index.html site.css site.js favicon.svg
       assets/tokens.css assets/base.css assets/components.css assets/scene.css assets/showcase.css
       assets/parkinsans-latin-variable.woff2 assets/LICENSE-parkinsans.txt assets/fogReveal.js
       dice/dice.js images/des-fin-maelle-clair.webp].each do |file|
      expect(BUILD_DIR.join(file)).to exist, "missing #{file}"
    end
    expect(BUILD_DIR.glob("dice/assets/*.js")).not_to be_empty
  end

  it "copies the design tokens of the application without any divergent copy in the repository" do
    expect(BUILD_DIR.join("assets/tokens.css").read).to eq(Rails.root.join("app/assets/stylesheets/tokens.css").read)
    expect(Rails.root.glob("site/**/tokens.css")).to be_empty
  end

  it "stands alone: no external resource, no inline script or style, no missing file, bounded weight" do
    output, status = run_site("check", BUILD_DIR.to_s)

    expect(status).to be_success, output
  end

  it "has no network address outside the pages, styles and scripts it ships (dice library excluded) other than the repository" do
    urls = BUILD_DIR.glob("**/*.{html,css,svg}").flat_map { |file| file.read.scan(%r{https?://[^\s"'()<>]+}) }.uniq

    expect(urls - [ "http://www.w3.org/2000/svg" ]).to all(start_with("https://github.com/GastonLeYeti/WorldMaker84"))
  end

  it "fails the check when a page loads an external resource" do
    Dir.mktmpdir("site-check", Rails.root.join("tmp").to_s) do |dir|
      FileUtils.cp_r(BUILD_DIR.children, dir)
      index = Pathname.new(dir).join("index.html")
      index.write(index.read.sub("</head>", %(<link rel="stylesheet" href="https://cdn.example.test/x.css"></head>)))

      output, status = run_site("check", dir)

      expect(status).not_to be_success
      expect(output).to include("cdn.example.test")
    end
  end

  it "uses the headline of the application home page" do
    headline = I18n.t("home.show.headline")

    expect(BUILD_DIR.join("index.html").read.gsub("’", "'")).to include("<h1 id=\"v-title\" class=\"sc-title ds-display\">#{headline}</h1>")
  end
end
