require "rails_helper"

# Acceptance (ticket "Écran : page publique du mode TV"): the banner « Fin du
# mode TV dans 1 h » is readable from afar through a typographic token, never
# a size written in the stylesheet.
#
# Contract asked of the developer: the element holding the banner text carries
# the class `tv-screen__ending-soon` (see TvScreen.test.jsx); a rule of a
# stylesheet of app/assets/stylesheets whose selector names that class in full
# (`.tv-screen__ending-soon`, not composed with `&`) sets
# its `font-size` to `var(--text-h1)` or `var(--text-hero)` (a clamp() between
# those two tokens is accepted). Literal colours and style= attributes are
# already forbidden everywhere by css_tokens_spec.rb.
RSpec.describe "TV screen styles", type: :design_system do
  let(:banner_class) { "tv-screen__ending-soon" }

  # [selector, declarations] of every rule naming the banner class.
  def banner_rules
    Rails.root.glob("app/assets/stylesheets/**/*.css").flat_map do |file|
      file.read.gsub(%r{/\*.*?\*/}m, "").scan(/([^{}]+)\{([^{}]*)\}/).select { |selector, _| selector.include?(".#{banner_class}") }
    end
  end

  def font_sizes
    banner_rules.flat_map { |_, body| body.scan(/font-size\s*:\s*([^;]+)/).flatten.map(&:strip) }
  end

  it "sizes the banner text with the --text-h1 or --text-hero token" do
    expect(font_sizes).not_to be_empty
    expect(font_sizes).to all(match(/var\(--text-(h1|hero)\)/))
  end

  it "writes no literal size (px, rem, em, pt) for the banner text" do
    expect(font_sizes).not_to be_empty
    expect(font_sizes.join(" ").gsub(/var\([^)]*\)/, "")).not_to match(/\d+(\.\d+)?(px|rem|em|pt)\b/)
  end
end
