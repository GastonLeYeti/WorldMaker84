require "rails_helper"

# Acceptance (ticket "Intégrer les tokens du design system v2"): the
# components demonstration page exists in local environments only. Its path is
# left to the developer: the spec finds the GET route whose path contains
# design-system, components, composants, styleguide or ui-kit.
RSpec.describe "Design system components demonstration page", type: :request do
  include DesignTokensHelpers

  PATH_PATTERN = /design-system|design_system|components|composants|styleguide|ui-kit/

  def page_paths
    Rails.application.routes.routes
         .select { |route| route.verb.to_s.include?("GET") }
         .map { |route| route.path.spec.to_s.sub("(.:format)", "") }
         .grep(PATH_PATTERN)
  end

  def production_routes
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "DATABASE_URL" => nil,
           "MAILER_SENDER" => "service@exemple.test", "MAILER_HOST" => "app.exemple.test" }
    output, status = Open3.capture2e(env, "bin/rails", "routes", chdir: Rails.root.to_s)
    expect(status).to be_success, output
    output
  end

  let(:html) do
    get page_paths.first.to_s
    Nokogiri::HTML(response.body)
  end

  before { require "open3" }

  it "is routed in local environments (development and test)" do
    expect(page_paths).not_to be_empty
  end

  it "answers 200 with an HTML document" do
    path = page_paths.first.to_s
    expect(path).not_to be_empty

    get path

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/html")
  end

  it "is absent from the routes evaluated in production (404)" do
    expect(production_routes.lines.grep(PATH_PATTERN)).to be_empty
    expect(production_routes).to match(%r{/users/sign_in})
  end

  it "shows a button with an accessible name for each icon-only button" do
    icon_buttons = html.css("button[aria-label]")

    expect(icon_buttons).not_to be_empty
    expect(icon_buttons.map { |node| node["aria-label"].to_s.strip }).to all(satisfy { |label| !label.empty? })
  end

  it "shows every button without text with an aria-label" do
    nameless = html.css("button").select { |button| button.text.strip.empty? && button["aria-label"].to_s.strip.empty? }

    expect(html.css("button")).not_to be_empty
    expect(nameless).to be_empty
  end

  it "shows a text input associated with a label (label for)" do
    input = html.css("input[type=text], input[type=email], input:not([type])").first

    expect(input).not_to be_nil
    expect(html.css("label[for='#{input['id']}']")).not_to be_empty
  end

  it "shows the switch as a real checkbox linked to its label" do
    checkbox = html.css("input[type=checkbox]").first

    expect(checkbox).not_to be_nil
    expect(checkbox["id"]).not_to be_blank
    expect(html.css("label[for='#{checkbox['id']}']")).not_to be_empty
  end

  it "shows the segmented control announcing its selected segment" do
    expect(html.css("[aria-pressed='true'], [aria-checked='true'], [aria-selected='true'], [aria-current], input[type=radio]:checked")).not_to be_empty
  end

  it "shows components in their disabled state" do
    expect(html.css("[disabled], [aria-disabled='true']")).not_to be_empty
  end

  it "shows the selected state of the card or panel" do
    expect(html.css("[aria-selected='true'], [aria-current], [data-selected], [class*='selected']")).not_to be_empty
  end

  it "writes example maluses with the typographic minus U+2212" do
    expect(html.text).to include("−")
  end

  it "takes every accessible label from config/locales/fr.yml" do
    labels = (html.css("label").map(&:text) + html.css("[aria-label]").map { |node| node["aria-label"] }).map(&:strip).reject(&:empty?)
    translations = flatten_values(YAML.load_file(Rails.root.join("config/locales/fr.yml")))

    expect(labels).not_to be_empty
    expect(labels - translations).to be_empty
  end

  def flatten_values(node)
    node.is_a?(Hash) ? node.values.flat_map { |value| flatten_values(value) } : [ node.to_s.strip ]
  end
end
