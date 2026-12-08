# Helpers for the screen of the deletion of a failed party (button,
# confirmation popup). The ticket leaves the placement to the developer, so the
# specs DISCOVER it among the pages of the party (dashboard, player tab, game
# master tab — see PartyClosingScreenHelpers#candidate_pages).
#
# Contract asked of the developer (the specs need fixed names):
# - the trigger is a <button> whose text or aria-label matches
#   /supprimer la partie/i, of the danger variant (class `ds-button--danger`),
#   outside any popup, and it sends nothing by itself (type="button", not in a
#   form posting to the deletion route); it exists in the HTML only for the
#   game master of a party "en échec";
# - the confirmation is the popup of the design system (PopupComponent: a
#   native <dialog>, or an element role="dialog" with aria-modal="true"),
#   carrying an accessible name; inside it, a real <form method="post"> whose
#   action is the deletion route of this very party
#   (`POST /parties/:party_id/delete`) with its authenticity token, a submit
#   button of the danger variant, a dismiss button (<button type="button">), a
#   live region (role="alert", role="status" or aria-live) already in the
#   markup to announce a refusal, a text taken from `parties.delete.*` of
#   config/locales/fr.yml saying that the deletion is definitive and that no
#   archive is kept, and no field to fill (the name of the party is
#   not typed again);
# - in the game master tab, the control lives in the `sensitive_actions`
#   section (the slot reserved to the sensitive actions);
# - every text comes from config/locales/fr.yml (an interpolation `%{name}`
#   stands for any text).
# Not automatable here: the focus trap, Escape and the focus return, the
# display and the announcement of a refusal inside the popup (browser
# behaviour), the 44 px target, the contrast, the automated accessibility
# audit, the justification of the placement and of the confirmation level in
# the pull request.
module PartyDeleteScreenHelpers
  DELETE_TRIGGER = /supprimer la partie/i
  DELETED_NAME = "Les Brumes d'Ys".freeze

  # Buttons or links of +document+ that start the deletion (outside popups).
  def delete_triggers_in(document)
    document.css("button, a[href], [role=button], input[type=submit]").select do |node|
      label = [ node.text, node["aria-label"], node["value"] ].compact.join(" ")
      label.match?(DELETE_TRIGGER) && node.ancestors("dialog, [role=dialog]").empty?
    end
  end

  # Forms of +document+ posting to a deletion route, whatever the party.
  def delete_forms_in(document) = document.css("form[action$='/delete']")

  # The popup of +document+ holding the deletion form of +party+.
  def delete_dialog_in(document, party)
    document.css("dialog, [role=dialog]").find { |node| node.at_css("form[action='#{delete_path(party)}']") }
  end

  # The deletion popup of +party+, looked up on every candidate page.
  def find_delete_dialog(party) = candidate_pages(party).filter_map { |document| delete_dialog_in(document, party) }.first

  def failed_party_named(name = DELETED_NAME) = create(:party, :failed, name: name)

  def make_delete_gm(user, party) = create(:party_membership, :game_master, party: party, user: user)

  def make_delete_player(user, party) = create(:party_membership, :player, party: party, user: user)

  # Changes the status of +party+ behind the back of an open page.
  def set_deleted_party_status(party, trait)
    Party.where(id: party.id).update_all(status: Party.statuses.fetch(trait.to_s))
  end

  # Text of the <main> of the dashboard, for the signed-in account.
  def dashboard_main_text
    get DashboardController::PATH
    Nokogiri::HTML(response.body).at_css("main")&.text.to_s.squish
  end

  # Authenticity token carried by +form+.
  def token_of(form) = form.at_css("input[type=hidden][name=authenticity_token]")&.[]("value")
end
