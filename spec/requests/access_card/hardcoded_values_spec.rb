require "rails_helper"

# Acceptance (ticket "Carte d'accès…", design-system rule): no literal colour,
# font family, pixel radius, style attribute or interface text outside the
# tokens, components and config/locales.
RSpec.describe "Access panel: design system and locale usage", type: :request do
  include AccessPanelHelpers

  let(:view_files) do
    Rails.root.glob("app/{views/devise/{sessions,passwords,shared},views/layouts,components}/**/*").select(&:file?)
         .reject { |file| file.to_s.match?(/mailer/) }
  end
  let(:stylesheets) { Rails.root.glob("app/{assets/stylesheets,frontend}/**/*.css").reject { |file| file.read.include?(":root") } }

  it "has no literal colour, style attribute or font-family in the views and components" do
    offenders = view_files.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|\sstyle=|font-family/) }

    expect(offenders.map(&:to_s)).to be_empty
  end

  it "has no literal colour, font family or pixel radius in the stylesheets outside the token file" do
    offenders = stylesheets.select do |file|
      # @font-face declares a family name by nature; possessive quantifiers keep
      # `font-family: var(...)` (with spaces) from matching by backtracking.
      source = file.read.gsub(/@font-face\s*\{[^}]*\}/m, "")
      source.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|font-family\s*+:\s*+(?!var\()|border-radius\s*:\s*[0-9.]+(px|rem|em)/)
    end

    expect(offenders.map(&:to_s)).to be_empty
  end

  it "has a component for the AuthVisual and for the access card" do
    expect(defined?(AuthVisualComponent)).to be_truthy
    expect(defined?(AccessCardComponent)).to be_truthy
  end

  describe "interface texts of the three steps all come from config/locales" do
    let(:account) { User.create!(pseudo: "Player", email: "player@example.com", password: AccessPanelHelpers::PASSWORD) }

    [ "/users/sign_in", "/users/password/new" ].each do |path|
      it "on #{path}" do
        get path
        texts = doc.css("[data-access-card] label, [data-access-card] button, [data-access-card] h1, [data-access-card] h2, " \
                        "[data-access-card] h3, [data-access-card] legend, [data-access-card] a, [data-access-card] [role=tab], " \
                        "[data-access-card] input[type=submit]")
                   .map { |node| (node["value"].presence || node["aria-label"].presence || node.text).squish }.reject(&:empty?)

        expect(texts).not_to be_empty
        expect(texts - locale_values).to be_empty
      end
    end

    it "on /users/password/edit" do
      get "/users/password/edit", params: { reset_password_token: account.send_reset_password_instructions }
      texts = doc.css("[data-access-card] label, [data-access-card] button, [data-access-card] h2, [data-access-card] input[type=submit]")
                 .map { |node| (node["value"].presence || node.text).squish }.reject(&:empty?)

      expect(texts).not_to be_empty
      expect(texts - locale_values).to be_empty
    end
  end
end
