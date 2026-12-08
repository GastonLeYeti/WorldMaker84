require "nokogiri"
require "yaml"

# Helpers for the design system acceptance specs: reading the documented
# tokens (docs/design-system-worldmaker84.md), the CSS custom properties,
# and computing WCAG 2.x contrast ratios.
module DesignTokensHelpers
  COLOR_PATTERN = /#[0-9a-fA-F]{6}\b|rgba?\([^)]*\)/
  PAGE_BACKGROUND = "#0E0D0C".freeze
  SURFACE = "#151413".freeze
  SURFACE_2 = "#1D1B19".freeze
  INK = "#F4EFE7".freeze

  def design_system_text
    Rails.root.join("docs/design-system-worldmaker84.md").read
  end

  # Text of section "2. Tokens" (table and tab colours).
  def tokens_section
    design_system_text[/^## 2\. Tokens.*?(?=^## 3\.)/m].to_s
  end

  def documented_color_values
    tokens_section.scan(COLOR_PATTERN).map { |value| normalize_color(value) }.uniq
  end

  def stylesheet_files
    Rails.root.glob("app/{assets/stylesheets,frontend}/**/*.{css,scss}")
  end

  # Declarations `--name: value;` found in the stylesheets, as [file, name, value].
  def custom_properties
    stylesheet_files.flat_map do |file|
      file.read.scan(/(--[\w-]+)\s*:\s*([^;}]+);/).map { |name, value| [ file, name, value.strip ] }
    end
  end

  def color_custom_properties
    custom_properties.select { |_, _, value| value.match?(/\A(#[0-9a-fA-F]{6}|rgba?\([^)]*\))\z/) }
  end

  # Canonical form of a colour: "r,g,b,a" with numeric components.
  def normalize_color(value)
    value = value.strip
    return hex_to_rgba(value) if value.start_with?("#")

    numbers = value[/\((.*)\)/, 1].split(/[\s,\/]+/).map(&:to_f)
    numbers << 1.0 if numbers.length == 3
    numbers.join(",")
  end

  def hex_to_rgba(hex)
    (hex.delete("#").scan(/../).map { |pair| pair.to_i(16).to_f } << 1.0).join(",")
  end

  def rgba_components(value)
    normalize_color(value).split(",").map(&:to_f)
  end

  # Composites a colour over an opaque background and returns [r, g, b].
  def composite_over(foreground, background)
    r, g, b, alpha = rgba_components(foreground)
    bg_r, bg_g, bg_b, = rgba_components(background)
    [ r * alpha + bg_r * (1 - alpha), g * alpha + bg_g * (1 - alpha), b * alpha + bg_b * (1 - alpha) ]
  end

  def relative_luminance(rgb)
    r, g, b = rgb.map do |channel|
      c = channel / 255.0
      c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4
    end
    0.2126 * r + 0.7152 * g + 0.0722 * b
  end

  def contrast_ratio(foreground, background)
    lighter, darker = [
      relative_luminance(composite_over(foreground, background)),
      relative_luminance(rgba_components(background).first(3))
    ].sort.reverse
    (lighter + 0.05) / (darker + 0.05)
  end

  # Value of a documented token written as `Label `value`` in the §2 table.
  def documented_token(label)
    tokens_section[/#{Regexp.escape(label)}\s*`([^`]+)`/, 1]
  end
end

RSpec.configure { |config| config.include DesignTokensHelpers, type: :design_system }
