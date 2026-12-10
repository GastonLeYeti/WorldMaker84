require "nokogiri"
require "yaml"

# Helpers for the design system acceptance specs: reading the documented
# tokens (docs/design-system-worldmaker84.md), the CSS custom properties,
# and computing WCAG 2.x contrast ratios.
module DesignTokensHelpers
  COLOR_PATTERN = /#[0-9a-fA-F]{6}\b|rgba?\([^)]*\)/
  # Scene and primary ink of the dark theme (the document default).
  PAGE_BACKGROUND = "#0E1117".freeze
  INK = "#F3F5F8".freeze

  # Primitives of the two themes (docs/design-system-worldmaker84.md, section 2).
  THEMES = {
    "light" => { scene: "#E3E7EE", plane: "#FAFBFC", ink: "#11141A", ink_soft: "#4F5767", accent: "#A0106F" },
    "dark" => { scene: "#0E1117", plane: "#171B23", ink: "#F3F5F8", ink_soft: "#A3ACBB", accent: "#F46CCB" }
  }.freeze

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

  # Literal colours written in custom properties, as [file, name, colour]. A
  # primitive is either one colour or light-dark(light, dark): both are listed.
  def color_custom_properties
    one = /#[0-9a-fA-F]{6}|rgba?\([^)]*\)/
    custom_properties.flat_map do |file, name, value|
      next [] unless value.match?(/\A(#{one}|light-dark\(\s*(#{one})\s*,\s*(#{one})\s*\))\z/)

      value.scan(one).map { |color| [ file, name, color ] }
    end
  end

  # Custom property names declared twice in the same rule.
  def duplicated_custom_properties
    stylesheet_files.flat_map do |file|
      file.read.gsub(%r{/\*.*?\*/}m, "").scan(/\{([^{}]*)\}/).flat_map do |(body)|
        body.scan(/(--[\w-]+)\s*:/).flatten.tally.select { |_, count| count > 1 }.keys
      end
    end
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
