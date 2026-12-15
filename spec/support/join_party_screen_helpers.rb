# Helpers for the screen "Rejoindre une partie" (Trello lTY5i8LM): a party code
# to enter, or the nominative invitations received, to accept or decline.
#
# Contract fixed by the acceptance specs (the ticket leaves the names free). The server side already exists on main
# (POST /parties/join, GET /invitations, POST /invitations/:id/accept|decline):
# the screen reuses those routes and adds their HTML answers.
# - screen: `GET /rejoindre` (HTML), signed-in accounts only (a visitor is sent
#   to the sign-in page); the "Rejoindre une partie" button of the dashboard
#   links to it;
# - code: a real `<form method="post" action="/parties/join">` holding a text
#   `<input name="code">` tied to its `<label>` ("Code de partie"), rendered
#   through FieldComponent (`.ds-field`), and a submit button
#   (ButtonComponent, `.ds-button`). The code never travels in a URL;
# - every refusal of a code (unknown, revoked, regenerated, full or closed
#   party: client decision of 27/10/2026, uniform answer) re-renders the screen
#   (422) or redirects to it, with the message `party_code.errors.invalid`
#   written next to the field: inside the nearest <form>, <fieldset> or
#   <section> holding the field, and announced (aria-describedby of the field,
#   or a live region: role="alert", role="status" or aria-live);
# - too many entries (rate limit, 429): the screen is rendered with a message
#   from fr.yml holding "trop de tentatives", written and announced next to
#   the field in the same way;
# - invitations: a section headed "Invitations reçues" listing the own pending
#   nominative invitations only; each entry shows the party name, the pseudo
#   and the readable identifier of its game master (the hyphen may be the
#   non-breaking U+2011, a leading "#" is free), and holds two real forms:
#   `<form method="post" action="/invitations/:id/accept">` with a submit
#   button named "Accepter…" and `<form method="post"
#   action="/invitations/:id/decline">` with a submit button named "Refuser…";
#   the accessible name or description (aria-describedby) of each button holds
#   the party name, so that two entries are told apart;
# - accepting (HTML) redirects to the next step, the creation of the sheet
#   `GET /parties/:party_id/characters/new`, where a message from fr.yml is
#   announced in a live region; declining (HTML) comes back to the screen with
#   a message from fr.yml announced in a live region;
# - a refused acceptance (full party: `party_invitations.errors.party_full`,
#   closed party: `party_invitations.errors.party_closed`) re-renders the
#   screen (422) or redirects to it, with the message written inside the
#   entry of that invitation (the smallest element holding its party name and
#   its accept form);
# - a valid code (HTML) redirects to the same next step, the creation of the
#   sheet of the joined party;
# - every text comes from config/locales/fr.yml.
module JoinPartyScreenHelpers
  SCREEN_PATH = "/rejoindre".freeze
  CODE_JOIN_PATH = "/parties/join".freeze
  LIVE_REGION = "[role='alert'], [role='status'], [aria-live]".freeze
  GROUPS = %w[form fieldset section].freeze

  def open_join_screen = get(SCREEN_PATH)

  # Lands on the page answered to the last request (redirections followed).
  def landed_doc
    follow_redirect! while response.redirect?
    Nokogiri::HTML5(response.body)
  end

  # Normalized text of a node: non-breaking hyphens and spaces read as plain ones.
  def plain_text(node) = node.text.tr("‑  ", "-  ").squish

  # Submits the code form of the screen, as a browser does (HTML, body only).
  def submit_code(code) = post(CODE_JOIN_PATH, params: { code: code })

  def accept_from_screen(invitation) = post("/invitations/#{invitation.id}/accept")

  def decline_from_screen(invitation) = post("/invitations/#{invitation.id}/decline")

  def character_creation_path(party) = "/parties/#{party.id}/characters/new"

  def code_input(doc) = doc.at_css("input[name='code']")

  def code_form(doc)
    doc.css("form").find { |form| form.at_css("input[name='code']") }
  end

  # Nearest grouping element (form, fieldset, section) around the code field.
  def code_group(doc)
    input = code_input(doc)
    input && input.ancestors.find { |node| GROUPS.include?(node.name) }
  end

  def invitations_section(doc)
    heading = doc.css("h1, h2, h3, h4").find { |node| plain_text(node).match?(/\AInvitations reçues/i) }
    return nil unless heading

    labelled = heading["id"] && doc.at_css("[aria-labelledby~='#{heading['id']}']")
    labelled || heading.ancestors("section, article").first || heading.parent
  end

  def accept_form(doc, invitation) = doc.at_css("form[action$='/invitations/#{invitation.id}/accept']")

  def decline_form(doc, invitation) = doc.at_css("form[action$='/invitations/#{invitation.id}/decline']")

  # Smallest element holding the party name and the accept form of +invitation+.
  def invitation_entry(doc, invitation)
    form = accept_form(doc, invitation)
    form && form.ancestors.find { |node| plain_text(node).include?(invitation.party.name) }
  end

  def listed_party_names(doc, invitations)
    invitations.select { |invitation| accept_form(doc, invitation) }.map { |invitation| invitation.party.name }
  end

  # True when +message+ is announced: inside a live region, or in an element
  # referenced by the aria-describedby of +field+.
  def announced?(doc, message, field: nil)
    in_live = doc.css(LIVE_REGION).any? { |node| plain_text(node).include?(message) }
    described = field && field["aria-describedby"].to_s.split.any? { |id| doc.at_css("##{id}")&.then { |node| plain_text(node).include?(message) } }
    in_live || described.present?
  end

  # True when +text+ is a value of fr.yml (an interpolation stands for any text).
  def localized_text?(text)
    locale_values.include?(text) || locale_patterns.any? { |pattern| pattern.match?(text) }
  end

  # Localized texts announced in the live regions of +doc+ that the page
  # at +path+, opened directly, does not announce (the feedback of the action).
  def new_announcements(doc, path)
    announced = doc.css(LIVE_REGION).map { |node| plain_text(node) }.reject(&:empty?)
    get path
    baseline = Nokogiri::HTML5(response.body).css(LIVE_REGION).map { |node| plain_text(node) }
    (announced - baseline).select { |text| localized_text?(text) }
  end

  def submit_button(form) = form&.at_css("button[type='submit'], button:not([type]), input[type='submit']")

  # Accessible name plus description (aria-describedby) of +node+.
  def name_and_description(doc, node)
    described = node["aria-describedby"].to_s.split.filter_map { |id| doc.at_css("##{id}")&.text }.join(" ")
    [ accessible_name(doc, node), described ].join(" ").tr("‑ ", "- ").squish
  end

  # Page text for comparison between two refusals: the CSRF tokens and the
  # entered code (echoed back in the field) left aside.
  def comparable_main(doc, entered)
    main = doc.at_css("main") || doc.at_css("body")
    plain_text(main).gsub(entered.to_s, "<code>")
  end

  def emails_of_all_accounts = User.pluck(:email)

  def invalid_code_message = I18n.t("party_code.errors.invalid", locale: :fr, raise: true)
end

# A player "Gaston" with no party, two game masters with their tables, and an
# outsider: the cast of the screen specs.
RSpec.shared_context "écran Rejoindre une partie" do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyCodeHelpers
  include InvitationResponseHelpers
  include CharacterCreationScreenHelpers
  include JoinPartyScreenHelpers

  let(:player) { create(:user, pseudo: "Gaston") }
  let(:outsider) { create(:user, pseudo: "Etranger") }
  let(:kaelen) { create(:user, pseudo: "Kaelen") }
  let(:sylve) { create(:user, pseudo: "Sylve") }
  let(:brume) { create(:party, :ready, name: "Les Tours de Brume") }
  let(:verger) { create(:party, :ready, name: "Le Verger des Lames") }

  def invite(party, invitee, creator, *traits)
    create(:party_invitation, *traits, party: party, creator: creator, invited_user: invitee)
  end
end
