require "rails_helper"

# Acceptance (ticket "Intégrer les tokens du design system v2"): tokens are
# defined once, as CSS custom properties, identical to the document, and no
# colour is written literally anywhere else.
RSpec.describe "Design system CSS tokens", type: :design_system do
  let(:token_files) { color_custom_properties.map(&:first).uniq }
  # E-mail templates are the only place where literal inline styles are
  # imposed: mail clients ignore external stylesheets and custom properties,
  # so the e-mail views inline values derived from the tokens. The e-mail
  # spec checks that those colours are tokens and that inline styles stay
  # confined to e-mails.
  let(:email_templates) { Rails.root.glob("app/views/{layouts/mailer.*,devise/mailer/**/*}") }
  let(:applicative_sources) do
    Rails.root.glob("app/{views,components,helpers,assets/stylesheets,frontend}/**/*")
         .select(&:file?)
         .reject { |file| email_templates.include?(file) }
         .reject { |file| token_files.include?(file) }
         .reject { |file| file.to_s.match?(/\.(png|jpe?g|svg|ico|woff2?|ttf)\z/) }
  end

  it "defines the colour tokens as CSS custom properties in a single file" do
    expect(color_custom_properties).not_to be_empty
    expect(token_files.length).to eq(1)
  end

  it "documents at least the colour tokens of section 2" do
    expect(documented_color_values.length).to be >= 30
  end

  it "defines a custom property for every documented colour, with the documented value" do
    defined = color_custom_properties.map { |_, _, value| normalize_color(value) }

    expect(documented_color_values - defined).to be_empty
  end

  it "defines no colour custom property outside the documented tokens" do
    undocumented = color_custom_properties.reject do |_, _, value|
      documented_color_values.include?(normalize_color(value))
    end

    expect(undocumented.map { |_, name, value| "#{name}: #{value}" }).to be_empty
  end

  it "declares each custom property name only once per rule (a primitive is one light-dark() declaration)" do
    expect(duplicated_custom_properties).to be_empty
  end

  it "declares each colour token once in the whole token file" do
    names = custom_properties.select { |file, _, value| token_files.include?(file) && value.match?(/\A(#|rgb|light-dark)/) }.map { |_, name, _| name }

    expect(names.tally.select { |_, count| count > 1 }.keys).to be_empty
  end

  it "has no literal colour (#xxxxxx, rgb(, rgba() outside the token file" do
    offenders = applicative_sources.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(/) }

    expect(color_custom_properties).not_to be_empty
    expect(offenders.map(&:to_s)).to be_empty
  end

  it "has no style= attribute in views and components" do
    offenders = Rails.root.glob("app/{views,components}/**/*").select(&:file?).reject { |file| email_templates.include?(file) }
                  .select { |file| file.read.match?(/\sstyle=/) }

    expect(color_custom_properties).not_to be_empty
    expect(offenders.map(&:to_s)).to be_empty
  end

  it "never draws a hairline with border: (box-shadow inset only)" do
    css = stylesheet_files.map(&:read).join.gsub(%r{/\*.*?\*/}m, "")
    borders = css.scan(/(?<![\w-])border(?:-(?:top|right|bottom|left|color|width|style))?\s*+:\s*+(?!none\b|0\b)[^;}]+/)

    expect(css).to match(/box-shadow:\s*inset/)
    expect(borders).to be_empty
  end

  it "uses tabular figures" do
    expect(stylesheet_files.map(&:read).join).to include("tabular-nums")
  end

  it "declares and loads the Parkinsans font, self-hosted, with its licence" do
    css = stylesheet_files.map(&:read).join

    expect(css).to include("Parkinsans")
    expect(css).to include("@font-face")
    expect(css).not_to match(/fonts\.(googleapis|bunny)\.net/)
    expect(Rails.root.join("app/assets/fonts/LICENSE-parkinsans.txt")).to exist
  end

  it "keeps no font family other than Parkinsans" do
    css = stylesheet_files.map(&:read).join

    expect(css).not_to match(/Instrument Serif|Manrope|Spectral/)
  end

  it "defines both themes: light and dark values for every graphite step" do
    css = Rails.root.join("app/assets/stylesheets/tokens.css").read

    (0..10).each { |step| expect(css).to match(/--g#{step}:\s*light-dark\(/) }
    expect(css).to include('[data-theme="light"]', '[data-theme="dark"]')
  end
end
