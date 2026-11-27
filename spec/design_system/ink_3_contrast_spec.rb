require "rails_helper"

# Acceptance (ticket "Intégrer les tokens du design system v2"): the client
# decided to change the value of the "Encre 3" token so that text using it
# reaches 4.5:1 on every background where it carries text.
RSpec.describe "Encre 3 token contrast", type: :design_system do
  let(:previous_value) { "rgba(244,239,231,0.44)" }
  let(:ink_3) { documented_token("Encre 3") }
  let(:ink_2) { documented_token("Encre 2") }

  {
    "page background #0E0D0C" => DesignTokensHelpers::PAGE_BACKGROUND,
    "surface #151413" => DesignTokensHelpers::SURFACE,
    "surface 2 #1D1B19" => DesignTokensHelpers::SURFACE_2
  }.each do |label, background|
    it "reaches at least 4.5:1 on the #{label}" do
      expect(ink_3).not_to be_nil
      expect(contrast_ratio(ink_3, background)).to be >= 4.5
    end
  end

  it "no longer uses the previous value rgba(244,239,231,0.44) in the design system document" do
    expect(design_system_text.gsub(/\s/, "")).not_to include(previous_value)
  end

  it "no longer uses the previous value anywhere in the application stylesheets" do
    sources = stylesheet_files.map(&:read).join.gsub(/\s/, "")

    expect(stylesheet_files).not_to be_empty
    expect(sources).not_to include(previous_value)
  end

  it "keeps Encre 3 less contrasted than Encre 2 on the page background" do
    expect(ink_3).not_to be_nil
    expect(contrast_ratio(ink_3, DesignTokensHelpers::PAGE_BACKGROUND))
      .to be < contrast_ratio(ink_2, DesignTokensHelpers::PAGE_BACKGROUND)
  end

  it "keeps Encre 2 less contrasted than Encre (hierarchy Encre > Encre 2 > Encre 3)" do
    expect(contrast_ratio(ink_2, DesignTokensHelpers::PAGE_BACKGROUND))
      .to be < contrast_ratio(DesignTokensHelpers::INK, DesignTokensHelpers::PAGE_BACKGROUND)
  end

  it "records the accessibility rule: accessibility fixes are taken autonomously" do
    section = design_system_text[/^#+ [^\n]*[Aa]ccessibilité.*?(?=^## |\z)/m].to_s

    expect(section).to match(/autonom/i)
  end

  it "marks the Encre 3 token as the contrast floor in the document" do
    expect(tokens_section).to match(/Encre 3[^\n]*plancher de contraste/)
  end
end
