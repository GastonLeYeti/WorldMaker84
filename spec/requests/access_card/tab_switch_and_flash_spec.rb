require "rails_helper"

# Acceptance (Trello nMOwewLL "Correctif : carte d'accès — changer d'onglet
# affiche toujours l'étape principale (connexion / inscription) ; messages flash
# mis en forme").
#
# Tab switching is behaviour of the Stimulus controller of the card: the
# examples render the page with the server, then run the real controller
# (app/javascript/controllers/access_card_controller.js, Stimulus of the
# importmap) over that HTML in jsdom (spec/support/access_card_dom/). jsdom
# computes no layout: an element is visible when neither it nor an ancestor
# carries the `hidden` attribute, the mechanism the card uses.
#
# Contract asked of the developer:
# - the tabs keep `role="tab"`, `data-tab-key` ("sign_in", "sign_up") and
#   `aria-controls`; the panels keep `role="tabpanel"`; steps keep `data-step`;
# - a flash message of the common layout is an element with `role="status"`
#   (notice) or `role="alert"` (alert) whose text is the message, carrying at
#   least one class styled in app/assets/stylesheets; its colours are read from
#   the rules whose last compound selector holds one of its classes (no pseudo
#   class), `var(--token)` resolved through the custom properties; without a
#   background of its own, the page background (#0E0D0C) is assumed;
# - the notice after the redirect of /users/sign_up sits inside the `<main>`
#   element of the page.
RSpec.describe "Access card: tab switching and flash messages", :access_card_dom, type: :request do
  include AccountsHelpers
  include DesignTokensHelpers

  # Ids of the fields of the sign-in and sign-up steps.
  def sign_in_fields = %w[user_email user_password]
  def sign_up_fields = %w[sign_up_pseudo sign_up_email sign_up_password]

  def page_html(path)
    get path
    expect(response).to have_http_status(:ok)
    response.body
  end

  def visible_ids(snapshot) = snapshot["visible_inputs"].map { |input| input["id"] }

  def visible_submit_actions(snapshot) = snapshot["visible_submits"].map { |button| button["form_action"] }

  def selected_keys(snapshot) = snapshot["tabs"].select { |tab| tab["selected"] == "true" }.map { |tab| tab["key"] }

  def visible_panels(snapshot) = snapshot["panels"].reject { |panel| panel["hidden"] }

  # The step of +key+ is shown complete and the other step shows no field.
  def expect_main_step(snapshot, key)
    shown, other = key == "sign_up" ? [ sign_up_fields, sign_in_fields ] : [ sign_in_fields, sign_up_fields ]
    action = key == "sign_up" ? "/users" : "/users/sign_in"

    expect(visible_ids(snapshot)).to include(*shown), "#{snapshot['label']}: fields #{visible_ids(snapshot)}"
    expect(visible_ids(snapshot) & other).to be_empty, "#{snapshot['label']}: fields #{visible_ids(snapshot)}"
    expect(visible_submit_actions(snapshot)).to eq([ action ]), "#{snapshot['label']}: submits #{snapshot['visible_submits']}"
    expect(visible_panels(snapshot).flat_map { |panel| panel["visible_steps"] }).to eq([ key ])
  end

  describe "criterion 1: given a visitor on /users/sign_in, when he activates the « Créer un compte » tab, " \
           "then the sign-up panel is never empty: Pseudo, Adresse e-mail, Mot de passe and the account " \
           "creation button are visible, and no sign-in field is visible" do
    it "shows the complete sign-up step and no sign-in field" do
      snapshots = drive_access_card(page_html("/users/sign_in"), %w[snapshot:loaded click:sign_up snapshot:sign_up])

      expect_main_step(snapshots.first, "sign_in")
      expect_main_step(snapshots.last, "sign_up")
    end
  end

  describe "criterion 2: given a visitor on /users/sign_up, when he activates the « Se connecter » tab, then " \
           "the sign-in panel is never empty: Adresse e-mail, Mot de passe and the sign-in button are visible, " \
           "and no sign-up field is visible" do
    it "shows the complete sign-in step and no sign-up field" do
      snapshots = drive_access_card(page_html("/users/sign_up"), %w[snapshot:loaded click:sign_in snapshot:sign_in])

      expect_main_step(snapshots.first, "sign_up")
      expect_main_step(snapshots.last, "sign_in")
    end
  end

  describe "criterion 3: given a visitor on /users/sign_in who switched to « Créer un compte », when he fills " \
           "a valid pseudo, e-mail and password and submits, then an account is created with the same result " \
           "as a sign-up made directly from /users/sign_up" do
    def submit_sign_up(email, pseudo)
      post "/users", params: { user: { pseudo: pseudo, email: email, password: valid_password } }
    end

    it "offers, after the switch, the visible sign-up form, which creates the account like the direct sign-up" do
      switched = drive_access_card(page_html("/users/sign_in"), %w[click:sign_up snapshot:switched]).first
      expect(visible_ids(switched)).to include(*sign_up_fields)
      expect(visible_submit_actions(switched)).to eq([ "/users" ])

      expect { submit_sign_up("switched@example.com", "Bascule") }.to change(User, :count).by(1)
      from_switch = [ response.status, response.location ]
      delete "/users/sign_out"

      page_html("/users/sign_up")
      expect { submit_sign_up("direct@example.com", "Direct") }.to change(User, :count).by(1)
      expect([ response.status, response.location ]).to eq(from_switch)
    end
  end

  describe "criterion 4: given a visitor on the access card, when he switches several times from one tab to " \
           "the other (there, back, there), then at every moment exactly one panel is visible, the other is " \
           "hidden for assistive technologies too (hidden attribute), and the active tab has " \
           "aria-selected=\"true\", the other aria-selected=\"false\"" do
    {
      "/users/sign_in" => %w[sign_up sign_in sign_up],
      "/users/sign_up" => %w[sign_in sign_up sign_in]
    }.each do |path, keys|
      it "keeps exactly one complete panel, hidden attribute and aria-selected in step, from #{path}" do
        actions = %w[snapshot:loaded] + keys.flat_map { |key| [ "click:#{key}", "snapshot:#{key}" ] }
        snapshots = drive_access_card(page_html(path), actions)

        snapshots.drop(1).zip(keys).each do |snapshot, key|
          active = snapshot["tabs"].find { |tab| tab["key"] == key }
          expect(visible_panels(snapshot).map { |panel| panel["id"] }).to eq([ active["controls"] ])
          expect(snapshot["panels"].count { |panel| panel["hidden"] }).to eq(snapshot["panels"].size - 1)
          expect(selected_keys(snapshot)).to eq([ key ])
          expect(snapshot["tabs"].map { |tab| tab["selected"] }).to all(be_in(%w[true false]))
          expect_main_step(snapshot, key)
        end
      end
    end
  end

  describe "criterion 5: given a keyboard-only visitor, when he activates the other tab with the keyboard " \
           "then moves on with Tab, then he reaches the fields and the button of the displayed step, with a " \
           "visible focus, and each tab has a target of at least 44 px" do
    # Focusable elements reached with Tab after the active tab.
    def after_active_tab(snapshot)
      sequence = snapshot["tab_sequence"]
      index = sequence.index { |node| node["role"] == "tab" && node["id"] == snapshot["active_element"]["id"] }
      expect(index).not_to be_nil, "the focused tab is not in the sequential navigation order"
      sequence.drop(index + 1)
    end

    { "/users/sign_in" => "sign_up", "/users/sign_up" => "sign_in" }.each do |path, key|
      it "reaches, with Tab, the fields and the button of the step of the tab activated by the keyboard (#{path})" do
        loaded = path.end_with?("sign_in") ? "sign_in" : "sign_up"
        snapshot = drive_access_card(page_html(path), [ "focus:#{loaded}", "key:ArrowRight", "snapshot:keyboard" ]).first

        expect(selected_keys(snapshot)).to eq([ key ])
        expect(snapshot["active_element"]["role"]).to eq("tab")
        reached = after_active_tab(snapshot)
        fields = key == "sign_up" ? sign_up_fields : sign_in_fields
        expect(reached.map { |node| node["id"] }).to include(*fields)
        expect(reached.map { |node| node["form_action"] }.compact.uniq).to eq([ key == "sign_up" ? "/users" : "/users/sign_in" ])
        expect(reached).to include(a_hash_including("type" => "submit"))
      end
    end

    it "keeps a visible focus style (:focus-visible outline) not removed on the tabs nor the fields" do
      css = stylesheet_files.map(&:read).join("\n").gsub(%r{/\*.*?\*/}m, "")

      expect(css).to match(/(^|[\s,}]):focus-visible\s*\{[^}]*outline\s*:\s*(?!none|0\b)[^;}]+/)
      removals = css.scan(/([^{}]+)\{([^{}]*)\}/).select do |selector, body|
        selector.match?(/access-card__tab|access-step|ds-field/) && !selector.include?("focus-visible") &&
          body.match?(/outline\s*:\s*(none|0)\b/)
      end
      expect(removals).to be_empty, "focus outline removed by: #{removals.map(&:first).map(&:strip)}"
    end

    it "gives each tab a target of at least 44 px (min-height of .access-card__tab)" do
      height = css_declarations_for([ "access-card__tab" ])["min-height"]

      expect(height).not_to be_nil
      expect(resolve_token(height).to_f).to be >= 44
    end
  end

  # ---- Flash messages of the common layout ---------------------------------

  # Rules of the stylesheets as [selector, body], comments removed.
  def css_rules
    css = stylesheet_files.map(&:read).join("\n").gsub(%r{/\*.*?\*/}m, "")
    css.scan(/([^{}]+)\{([^{}]*)\}/).map { |selector, body| [ selector.strip, body ] }
  end

  # True when the last compound of a selector part holds one of +classes+,
  # without pseudo-class.
  def styles_class?(part, classes)
    last = part.strip.split(/\s+|>|\+|~/).last.to_s
    !last.include?(":") && classes.any? { |name| last.match?(/\.#{Regexp.escape(name)}(?![\w-])/) }
  end

  def matching_rules(classes)
    css_rules.select { |selector, _| selector.split(",").any? { |part| styles_class?(part, classes) } }
  end

  # Declarations (property => value) of the rules styling +classes+, last wins.
  def css_declarations_for(classes)
    matching_rules(classes).each_with_object({}) do |(_, body), declarations|
      body.scan(/([\w-]+)\s*:\s*([^;]+)/).each { |property, value| declarations[property.strip] = value.strip }
    end
  end

  # Value of a custom property chain, e.g. "var(--c-ink)" -> "#F3F5F8" (dark
  # theme). light-dark(light, dark) resolves to its dark side and
  # color-mix(in srgb, X n%, transparent) to X with the alpha n/100.
  def resolve_token(value, depth = 0)
    value = value.to_s.strip
    return value if depth >= 10

    if (match = value.match(/\Avar\(\s*(--[\w-]+)\s*(?:,\s*(.+))?\)\z/))
      found = custom_properties.find { |_, name, _| name == match[1] }
      return resolve_token(found ? found[2] : match[2], depth + 1) if found || match[2]

      raw = Rails.root.glob("app/assets/stylesheets/tokens.css").first.read[/#{Regexp.escape(match[1])}:\s*([^;]+);/, 1]
      return resolve_token(raw, depth + 1)
    end
    if (match = value.match(/\Alight-dark\(\s*(.+?)\s*,\s*((?:#[0-9a-fA-F]{6}|rgba?\([^)]*\)))\s*\)\z/))
      return resolve_token(match[2], depth + 1)
    end
    if (match = value.match(/\Acolor-mix\(in srgb,\s*(.+?)\s+(\d+)%,\s*transparent\)\z/))
      red, green, blue, = rgba_components(resolve_token(match[1], depth + 1))
      return "rgba(#{red},#{green},#{blue},#{match[2].to_f / 100})"
    end
    value
  end

  def opaque(color)
    composite_over(color, DesignTokensHelpers::PAGE_BACKGROUND).map { |channel| format("%02X", channel.round) }.join.prepend("#")
  end

  def flash_node(text)
    Nokogiri::HTML(response.body).css("body *").find do |node|
      node.text.squish == text && node.element_children.none? { |child| child.text.squish == text }
    end
  end

  # The node is styled by the design system: no inline style, a class styled
  # in the stylesheets with tokens only, no hard-coded colour or font.
  def expect_design_system_styling(node)
    classes = node["class"].to_s.split
    rules = matching_rules(classes)
    bodies = rules.map(&:last).join(";")

    expect(([ node ] + node.css("*")).filter_map { |element| element["style"] }).to be_empty
    expect(rules).not_to be_empty, "no stylesheet rule styles the classes #{classes.inspect}"
    expect(bodies).to include("var(--")
    expect(bodies).not_to match(/#[0-9a-fA-F]{3,8}\b|rgba?\(|hsla?\(/), "hard-coded colour in #{rules.map(&:first)}"
    expect(bodies.scan(/font-family\s*:\s*([^;]+)/).flatten).to all(start_with("var("))
  end

  def contrast_of(node)
    declarations = css_declarations_for(node["class"].to_s.split)
    background = resolve_token(declarations["background-color"] || declarations["background"] || DesignTokensHelpers::PAGE_BACKGROUND)
    color = resolve_token(declarations["color"] || DesignTokensHelpers::INK)
    expect(background).to match(DesignTokensHelpers::COLOR_PATTERN), "background is not a plain colour: #{background}"
    expect(color).to match(DesignTokensHelpers::COLOR_PATTERN), "colour is not a plain colour: #{color}"

    contrast_ratio(color, opaque(background))
  end

  describe "criterion 6: given a signed-in user, when he opens /users/sign_up, then he is redirected to « Vos " \
           "tables » and « Vous êtes déjà connecté(e). » is rendered in a role=\"status\" element styled with " \
           "the design system classes and tokens (no inline style, no hard-coded colour or font), inside the " \
           "main content of the page and not above the layout" do
    let(:message) { "Vous êtes déjà connecté(e)." }

    before do
      account = create_user(email: "seated@example.com")
      sign_in_via_form(email: account.email)
      get "/users/sign_up"
      expect(response).to redirect_to(dashboard_path)
      follow_redirect!
    end

    it "renders the message in a role=\"status\" element" do
      node = flash_node(message)

      expect(node).not_to be_nil
      expect(node.ancestors.map { |ancestor| ancestor["role"] }.unshift(node["role"])).to include("status")
    end

    it "renders it inside the <main> element of « Vos parties », not above the layout" do
      node = flash_node(message)

      expect(node).not_to be_nil
      expect(node.ancestors.map(&:name)).to include("main")
    end

    it "styles it with design system classes and tokens only" do
      node = flash_node(message)
      status = ([ node ] + node.ancestors.to_a).find { |element| element["role"] == "status" }

      expect(status).not_to be_nil
      expect_design_system_styling(status)
    end
  end

  describe "criterion 7: given a page of the common layout receiving an alert (flash alert), when it is " \
           "displayed, then the message is rendered in a role=\"alert\" element styled by the design system, " \
           "with a text / background contrast of at least 4.5:1, and the access page (which displays its " \
           "messages in the card) does not display it twice" do
    let(:alert_text) { "Alerte de vérification QA." }

    # A test-only page of the common layout that receives a flash alert.
    before do
      text = alert_text
      stub_const("QaFlashProbeController", Class.new(ApplicationController) do
        skip_before_action :authenticate_user!, raise: false
        skip_after_action :verify_authorized, raise: false
        skip_after_action :verify_policy_scoped, raise: false

        define_method(:show) do
          flash.now[:alert] = text
          render inline: '<main class="qa-probe"><h1>Probe</h1></main>', layout: "application"
        end
      end)
      Rails.application.routes.disable_clear_and_finalize = true
      Rails.application.routes.draw { get "/qa_flash_probe" => "qa_flash_probe#show" }
    ensure
      Rails.application.routes.disable_clear_and_finalize = false
    end

    after { Rails.application.reload_routes! }

    def alert_node
      get "/qa_flash_probe"
      expect(response).to have_http_status(:ok)
      node = flash_node(alert_text)
      expect(node).not_to be_nil
      ([ node ] + node.ancestors.to_a).find { |element| element["role"] == "alert" }
    end

    it "renders the alert in a role=\"alert\" element" do
      expect(alert_node).not_to be_nil
    end

    it "styles the alert with design system classes and tokens only" do
      node = alert_node

      expect(node).not_to be_nil
      expect_design_system_styling(node)
    end

    it "gives the alert a text / background contrast of at least 4.5:1" do
      node = alert_node

      expect(node).not_to be_nil
      expect(contrast_of(node)).to be >= 4.5
    end

    it "does not display twice the alert of the access page (shown in the card)" do
      get dashboard_path
      expect(response).to redirect_to(new_user_session_path)
      message = flash[:alert]
      follow_redirect!

      expect(message).to be_present
      holders = Nokogiri::HTML(response.body).css("body *").select do |node|
        node.children.any? { |child| child.text? && child.text.squish == message }
      end
      expect(holders.size).to eq(1)
    end
  end
end
