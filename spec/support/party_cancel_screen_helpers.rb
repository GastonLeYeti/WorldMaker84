# Helpers for the screen of the cancellation of a party still being generated
# (button, confirmation popup). The ticket leaves the placement to the
# developer, so the specs DISCOVER it among the pages of the party (dashboard,
# player tab, game master tab — see PartyClosingScreenHelpers#candidate_pages).
#
# Contract asked of the developer (the specs need fixed names):
# - the trigger is a <button> whose text or aria-label matches
#   /annuler la partie/i, of the danger variant (class `ds-button--danger`),
#   outside any popup, and it sends nothing by itself (type="button", not in a
#   form posting to the cancellation route); it exists in the HTML only for the
#   game master of a party "en génération";
# - the confirmation is the popup of the design system (PopupComponent: a
#   native <dialog>, or an element role="dialog" with aria-modal="true"),
#   carrying an accessible name; inside it, a real <form method="post"> whose
#   action is the cancellation route of this very party
#   (`POST /parties/:party_id/cancel`) with its authenticity token, a submit
#   button of the danger variant, a dismiss button (<button type="button">), a
#   live region (role="alert", role="status" or aria-live) already in the
#   markup to announce a refusal, and no field to fill (the name of the party
#   is not typed again);
# - in the game master tab, the control lives in the `sensitive_actions`
#   section (the slot reserved to the sensitive actions);
# - every text comes from config/locales/fr.yml (an interpolation `%{name}`
#   stands for any text).
# Not automatable here: the focus trap, Escape and the focus return, the
# display and the announcement of a refusal inside the popup (browser
# behaviour), the 44 px target, the contrast, the automated accessibility
# audit, the justification of the placement and of the confirmation level in
# the pull request.
module PartyCancelScreenHelpers
  CANCEL_TRIGGER = /annuler la partie/i
  CANCELLED_NAME = "Les Brumes d'Ys".freeze

  # Buttons or links of +document+ that start the cancellation (outside popups).
  def cancel_triggers_in(document)
    document.css("button, a[href], [role=button], input[type=submit]").select do |node|
      label = [ node.text, node["aria-label"], node["value"] ].compact.join(" ")
      label.match?(CANCEL_TRIGGER) && node.ancestors("dialog, [role=dialog]").empty?
    end
  end

  # Forms of +document+ posting to a cancellation route, whatever the party.
  def cancel_forms_in(document) = document.css("form[action$='/cancel']")

  # The popup of +document+ holding the cancellation form of +party+.
  def cancel_dialog_in(document, party)
    document.css("dialog, [role=dialog]").find { |node| node.at_css("form[action='#{cancel_path(party)}']") }
  end

  # The cancellation popup of +party+, looked up on every candidate page.
  def find_cancel_dialog(party) = candidate_pages(party).filter_map { |document| cancel_dialog_in(document, party) }.first

  def generating_party_named(name = CANCELLED_NAME) = create(:party, :generating, name: name)

  def make_cancel_gm(user, party) = create(:party_membership, :game_master, party: party, user: user)

  def make_cancel_player(user, party) = create(:party_membership, :player, party: party, user: user)

  def set_party_status(party, trait)
    Party.where(id: party.id).update_all(status: Party.statuses.fetch(trait.to_s))
  end

  # Text of the <main> of the dashboard, for the signed-in account.
  def dashboard_main_text
    get DashboardController::PATH
    Nokogiri::HTML(response.body).at_css("main")&.text.to_s.squish
  end
end
