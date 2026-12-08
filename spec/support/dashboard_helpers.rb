# Helpers for the dashboard screen specs (ticket "Écran : tableau de bord").
#
# Contract asked of the developer (the ticket leaves the markup free, the specs
# need fixed landmarks):
# - the page stays at DashboardController::PATH, for a signed-in account only;
# - each list is a <section> holding its heading (h2/h3/h4) whose text starts
#   with « Vous menez » or « Vous jouez » (a count may follow);
# - a party card is (or contains) a link <a href> to the "Partie" tab of the
#   party: /parties/:id/partie, or /parties/:id/partie-mj for the game master;
#   the card is the highest element around that link holding no other card;
# - the fixed height of a card is declared in app/assets/stylesheets on a class
#   of the card (height or block-size, never auto), in px or through a token of
#   tokens.css;
# - « Créer une partie » / « Rejoindre une partie » are design system buttons
#   (ButtonComponent, class ds-button), either a link to a delivered screen or,
#   while that screen does not exist, an inert disabled button (never a dead
#   link).
module DashboardHelpers
  LISTS = { led: "Vous menez", played: "Vous jouez" }.freeze
  VARIANT_CLASSES = %w[ds-button--primary ds-button--secondary ds-button--tertiary ds-button--danger].freeze
  PARTY_HREF = %r{\A/parties/(\d+)(?:/|\z)}

  def dashboard_path = DashboardController::PATH

  # Creates an account with a distinctive e-mail address.
  def dashboard_account(pseudo)
    create(:user, pseudo: pseudo, email: "#{pseudo.downcase}-#{SecureRandom.hex(3)}@example.test")
  end

  def led_by(user, name:, state: :ready, **attributes)
    create(:party, state, name: name, **attributes).tap { |party| create(:party_membership, :game_master, party: party, user: user) }
  end

  def played_by(user, name:, gm:, state: :ready, **attributes)
    party = led_by(gm, name: name, state: state, **attributes)
    create(:party_membership, :player, party: party, user: user)
    party
  end

  # Signs in through the real form, CSRF token included.
  def sign_in_dashboard(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: account.password } }
  end

  def open_dashboard(params = {})
    get dashboard_path, params: params
  end

  # Parsed page, memoised per response body so that nodes compare equal
  # between two calls on the same response.
  def page_doc
    @parsed_pages ||= {}
    @parsed_pages[response.body] ||= Nokogiri::HTML(response.body)
  end

  def main_node = page_doc.at_css("main")

  # The <section> of a list: the innermost one whose heading names it.
  def list_section(key)
    label = LISTS.fetch(key)
    other = (LISTS.values - [ label ]).first
    found = page_doc.css("section").find do |section|
      headings = section.css("h2, h3, h4").map { |heading| heading.text.squish }
      headings.any? { |text| text.start_with?(label) } && headings.none? { |text| text.start_with?(other) }
    end
    found || raise(RSpec::Expectations::ExpectationNotMetError, "no <section> headed « #{label} » on the dashboard")
  end

  # Links of a node that point to a party.
  def party_links(node)
    return [] if node.nil?

    node.css("a[href]").select { |link| URI(link["href"]).path.match?(PARTY_HREF) }
  end

  def party_ids_in(node) = party_links(node).map { |link| URI(link["href"]).path[PARTY_HREF, 1].to_i }

  # The card around a party link: highest ancestor-or-self below +boundary+
  # that holds no other party link.
  def card_node(link, boundary)
    node = link
    node = node.parent while node.parent != boundary && party_links(node.parent).size == 1
    node
  end

  # Elements from the link up to its card, inclusive.
  def card_chain(link, card)
    chain = [ link ]
    chain << chain.last.parent until chain.last == card
    chain
  end

  def cards_of(key)
    section = list_section(key)
    party_links(section).map { |link| [ link, card_node(link, section) ] }
  end

  # Accessible name of an interactive element.
  def accessible_name(node)
    labelled_by = node["aria-labelledby"].to_s.split.map { |id| page_doc.at_css("##{id}")&.text }.join(" ")
    [ node["aria-label"], labelled_by, node.text, node["title"] ].map { |text| text.to_s.squish }.find(&:present?).to_s
  end

  # The link or button named +label+ in <main>; fails clearly when absent.
  def control_named(label)
    found = main_node.css("a, button").find { |node| accessible_name(node).include?(label) }
    found || raise(RSpec::Expectations::ExpectationNotMetError, "no link or button « #{label} » in <main>")
  end

  def fr_values(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    node.is_a?(Hash) ? node.values.flat_map { |value| fr_values(value) } : Array(node).map { |value| value.to_s.squish }
  end

  # CSS rules of the application stylesheets, as [selector, body] pairs.
  def css_rules
    @css_rules ||= Rails.root.glob("app/assets/stylesheets/**/*.css").flat_map do |file|
      file.read.gsub(%r{/\*.*?\*/}m, "").scan(/([^{}]+)\{([^{}]*)\}/).map { |selector, body| [ selector.squish, body ] }
    end
  end

  # Custom properties of tokens.css, name => value.
  def css_tokens
    @css_tokens ||= Rails.root.join("app/assets/stylesheets/tokens.css").read.scan(/(--[\w-]+)\s*:\s*([^;]+);/).to_h
  end

  # Value in px of a length ("148px", "var(--size-control)"), nil if unknown.
  def length_in_px(value)
    value = value.strip
    value = css_tokens[value[/\Avar\((--[\w-]+)\)\z/, 1]].to_s.strip if value.start_with?("var(")
    value[/\A([\d.]+)px\z/, 1]&.to_f
  end

  # Fixed heights (px) declared for +klass+: height / block-size, never auto.
  def fixed_heights_of(klass)
    css_rules.select { |selector, _| selector.match?(/\.#{Regexp.escape(klass)}(?![\w-])/) }.flat_map do |_, body|
      body.scan(/(?<![\w-])(?:height|block-size)\s*:\s*([^;]+)/).flatten.filter_map { |value| length_in_px(value) }
    end
  end

  # Fixed heights declared on the classes of the elements from link to card.
  def card_heights(link, card)
    card_chain(link, card).flat_map { |node| node["class"].to_s.split }.uniq.flat_map { |klass| fixed_heights_of(klass) }
  end
end
