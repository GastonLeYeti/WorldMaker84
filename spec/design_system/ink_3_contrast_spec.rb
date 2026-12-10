require "rails_helper"

# The secondary ink (--c-ink-soft) is the contrast floor of the design system:
# text using it reaches 4.5:1 on the scene and on a glass plane, in both
# themes. The primary ink and the accent text reach it too.
RSpec.describe "Secondary ink contrast", type: :design_system do
  DesignTokensHelpers::THEMES.each do |theme, colors|
    describe "#{theme} theme" do
      %i[scene plane].each do |ground|
        it "reaches at least 4.5:1 for the secondary ink on the #{ground}" do
          expect(contrast_ratio(colors[:ink_soft], colors[ground])).to be >= 4.5
        end

        it "reaches at least 4.5:1 for the primary ink on the #{ground}" do
          expect(contrast_ratio(colors[:ink], colors[ground])).to be >= 4.5
        end

        it "reaches at least 4.5:1 for the accent used as text on the #{ground}" do
          expect(contrast_ratio(colors[:accent], colors[ground])).to be >= 4.5
        end
      end

      it "keeps the secondary ink less contrasted than the primary ink" do
        expect(contrast_ratio(colors[:ink_soft], colors[:scene])).to be < contrast_ratio(colors[:ink], colors[:scene])
      end

      it "documents the primitives used here in the design system document" do
        colors.each_value { |value| expect(documented_color_values).to include(normalize_color(value)) }
      end
    end
  end

  it "records the accessibility rule: accessibility fixes are taken autonomously" do
    section = design_system_text[/^#+ [^\n]*[Aa]ccessibilité.*?(?=^## |\z)/m].to_s

    expect(section).to match(/autonom/i)
  end

  it "marks the secondary ink as the contrast floor in the document" do
    expect(tokens_section).to match(/--c-ink-soft[^\n]*plancher de contraste/)
  end
end
