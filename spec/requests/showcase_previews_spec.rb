require "rails_helper"

# The "showcase" group of the Lookbook feeds the images of the public site: every
# preview renders with the data of the fictional evening, marks what the capture
# script photographs, and the script knows exactly these previews.
RSpec.describe "Showcase previews", type: :request do
  route = Rails.application.config.view_component.previews.route
  examples = ShowcasePreview.examples
  foreign_names = /Nessa|Goule|Braise|Kaelen|Orhil|Nora|Ombrin|Ilan|Vaalen|Teo\b|Mira\b/

  it "catalogues the twenty-two renderings of the site" do
    expect(examples.size).to eq(22)
  end

  it "is the list of previews of the capture script" do
    script = Rails.root.join("script/capture_showcase.mjs").read
    listed = script[/export const PREVIEWS = \{(.*?)\n\}/m, 1].scan(/^\s+(\w+):/).flatten

    expect(listed).to match_array(examples.map(&:to_s))
  end

  examples.each do |example|
    it "renders showcase/#{example} with the data of the evening" do
      get "#{route}/showcase/#{example}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("data-capture=")
      expect(response.body).not_to match(foreign_names)
      expect(response.body).not_to match(/pas encore disponible|Bientôt|bientôt/)
    end
  end
end
