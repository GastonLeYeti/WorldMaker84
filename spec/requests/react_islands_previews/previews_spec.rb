require "rails_helper"

# Every Lookbook preview of a React component answers and carries the mount
# point the Vite "lookbook" entry mounts the component on.
RSpec.describe "React island previews", type: :request do
  previews = ViewComponent::Preview.all.select { |preview| preview.name.start_with?("ReactIslands::") }
  registry = Rails.root.glob("app/frontend/lookbook/*.jsx").map(&:read).join

  it "catalogues at least one preview per family" do
    expect(previews.map(&:preview_name)).to include(
      "react_islands/map_island", "react_islands/map_parts", "react_islands/planning", "react_islands/tv", "react_islands/controls",
      "react_islands/combat_table", "react_islands/combat_map", "react_islands/combat_zones", "react_islands/dice", "react_islands/tv_presence"
    )
  end

  previews.each do |preview|
    preview.examples.each do |example|
      it "renders #{preview.preview_name}/#{example}" do
        get "#{Rails.application.config.view_component.previews.route}/#{preview.preview_name}/#{example}"

        expect(response).to have_http_status(:ok)
        mount = response.body[/data-react-preview="([^"]+)"/, 1]
        expect(mount).to be_present
        expect(registry).to include(%("#{mount}":)).or include(%(  #{mount}:)).or include(%(  "#{mount}":))
        expect(response.body).to match(%r{/vite-test/assets/lookbook-[^"]+\.js})
      end
    end
  end
end
