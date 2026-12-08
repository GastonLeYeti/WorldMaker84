# Helpers for the screen of the party closing (button, confirmation popup and
# "Archives" history). The ticket leaves the placement to the developer, so the
# specs DISCOVER it.
#
# Contract asked of the developer:
# - the button is a <button> (or a link) whose text or aria-label matches
#   /fermer la partie/i, present in the HTML of a page of the party (dashboard,
#   player tab, game master tab) only for the game master of a "ready" party
#   that is not closed;
# - the popup is a native <dialog> or an element role="dialog" of the same
#   page (it may stay hidden until the button is used), carrying aria-modal
#   (not required for <dialog>) and an accessible name (aria-labelledby or
#   aria-label); inside it, a real <form method="post"> whose action is the
#   closing route (`POST /parties/:id/close`), a text <input
#   name="name_confirmation"> tied to a <label for>, a submit button of the
#   danger variant (class `ds-button--danger`), a cancel button
#   (<button type="button">) and a live region (role="alert", role="status" or
#   aria-live) already in the markup to announce a refusal;
# - the history is a section whose heading is exactly "Archives", on the
#   dashboard or on a page linked from it by a link whose text is "Archives";
#   it lists the closed parties of the user (any role) and offers no form nor
#   button;
# - every text comes from config/locales/fr.yml (an interpolation `%{name}`
#   stands for any text).
# Not automatable here: the focus trap, Escape and the focus return (criterion
# 6), the display and the announcement of the refusal inside the popup that
# stays open (criterion 2, browser behaviour), the 44 px targets and the
# contrast.
module PartyClosingScreenHelpers
  TRIGGER = /fermer la partie/i
  PARTY_NAME = "Les Brumes d'Ys".freeze

  def page_doc = Nokogiri::HTML(response.body)

  # Documents of the pages where the closing screen may live, for the signed-in
  # +user+ and +target+ (redirections followed, forbidden pages left out).
  def candidate_pages(target)
    paths = [ DashboardController::PATH, TabRegistry.find(:party, :player).path_for(target), TabRegistry.find(:party, :gm).path_for(target) ]
    paths.filter_map do |path|
      get path
      follow_redirect! if response.redirect?
      page_doc if response.status == 200
    end
  end

  def triggers_in(document)
    document.css("button, a[href], [role=button], input[type=submit]").select do |node|
      label = [ node.text, node["aria-label"], node["value"] ].compact.join(" ")
      label.match?(TRIGGER) && node.ancestors("dialog, [role=dialog]").empty?
    end
  end

  def dialog_in(document)
    document.css("dialog, [role=dialog]").find { |node| node.at_css("input[name=name_confirmation]") }
  end

  def accessible_name_of(node)
    labelled = node["aria-labelledby"].to_s.split.filter_map { |id| node.document.at_css("##{id}")&.text&.squish }.join(" ")
    labelled.presence || node["aria-label"].to_s.squish
  end

  def archives_section(document)
    heading = document.css("h1, h2, h3, h4").find { |node| node.text.squish.match?(/\AArchives\z/i) }
    return nil unless heading

    document.at_css("[aria-labelledby='#{heading['id']}']") || heading.ancestors("section, article").first || heading.parent
  end

  # The "Archives" section of the dashboard or of the page it links to.
  def find_archives_section
    get DashboardController::PATH
    section = archives_section(page_doc)
    return section if section

    link = page_doc.css("a[href]").find { |node| node.text.squish.match?(/\AArchives\z/i) }
    return nil unless link

    get link["href"]
    archives_section(page_doc)
  end

  def locale_patterns(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    return node.values.flat_map { |value| locale_patterns(value) } if node.is_a?(Hash)

    [ Regexp.new("\\A#{Regexp.escape(node.to_s.strip).gsub(/%\\\{\w+\\\}/, '.+')}\\z", Regexp::MULTILINE) ]
  end

  # Visible text nodes of +node+, leftovers of whitespace removed.
  def text_nodes_of(node)
    node.xpath(".//text()[not(ancestor::script) and not(ancestor::style)]").map { |text| text.text.squish }.reject(&:empty?)
  end

  def sign_in_member(user) = sign_in_through_form(user)

  def ready_party_named(name = PARTY_NAME) = create(:party, :ready, name: name)

  def make_gm(user, party) = create(:party_membership, :game_master, party: party, user: user)

  def make_player(user, party) = create(:party_membership, :player, party: party, user: user)

  def close_now(party, at: Time.utc(2026, 9, 1, 8, 0, 0)) = Party.where(id: party.id).update_all(closed_at: at)

  def closed_at_of_party(party) = Party.where(id: party.id).pick(:closed_at)
end

RSpec.configure { |config| config.include PartyClosingScreenHelpers, type: :party_closing_screen }
