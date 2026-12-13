require "rails_helper"

# Every state of the presence, generation and dashboard components is shown in
# both themes by its Lookbook preview.
RSpec.describe "Presence, generation and dashboard previews", type: :request do
  preview = TvPresenceComponentsPreview

  preview.examples.each do |example|
    it "renders tv_presence_components/#{example} in the light and the dark theme" do
      get "#{Rails.application.config.view_component.previews.route}/#{preview.preview_name}/#{example}"

      expect(response).to have_http_status(:ok)
      expect(response.body.scan(/data-scheme="(light|dark)"/).flatten).to eq(%w[light dark])
    end
  end
end
