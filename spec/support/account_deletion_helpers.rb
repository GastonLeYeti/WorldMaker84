# Helpers for the account deletion specs (Profile page, anonymisation).
#
# Contract asked of the developer (the ticket leaves the names free):
# - the deletion form lives in the "Supprimer le compte" block of the Profile
#   page (a section labelled by a heading "Supprimer le compte"); the route, the
#   HTTP verb and the confirmation field name are DISCOVERED from that form, so
#   that the developer picks them. The form is the one of the block holding a
#   visible text input (the confirmation) tied to its <label for>;
# - the expected word is exactly "supprimer" (also a value of fr.yml);
# - success: a redirect (the session is closed); refusal: a 4xx or a redirect,
#   with the message in an element with role="alert" (or role="status") whose
#   text comes from config/locales/fr.yml;
# - anonymisation: pseudo "Compte supprimé", no column of the row keeps the old
#   e-mail or the old pseudo; the row and its readable identifier are kept.
module AccountDeletionHelpers
  WORD = "supprimer".freeze
  ANONYMOUS_PSEUDO = "Compte supprimé".freeze
  PASSWORD = "correct horse battery staple".freeze

  def doc = Nokogiri::HTML(response.body)

  def profile_path_for_deletion = "/profil"

  def sign_in_user(user, remember: false)
    post "/users/sign_in", params: { user: { email: user.email, password: PASSWORD, remember_me: (remember ? "1" : "0") } }
  end

  # Section of the Profile page labelled by a heading "Supprimer le compte".
  def deletion_block(document = doc)
    heading = document.css("h1, h2, h3, h4").find { |node| node.text.squish.match?(/\Asupprimer (le|mon) compte\z/i) }
    return nil unless heading

    document.at_css("[aria-labelledby='#{heading['id']}']") || heading.ancestors("section, article").first
  end

  # { action:, verb:, field:, hidden: {...} } read from the deletion block of a
  # fresh session of +probe+ (a throwaway account that leads no party).
  def discover_deletion_form
    @discovered_deletion_form ||= begin
      probe = create(:user)
      session = open_session
      session.post "/users/sign_in", params: { user: { email: probe.email, password: PASSWORD } }
      session.get profile_path_for_deletion
      parse_deletion_form(Nokogiri::HTML(session.response.body)) || raise("no deletion form in the « Supprimer le compte » block of the Profile page")
    end
  end

  def parse_deletion_form(document)
    form = deletion_block(document)&.css("form")&.find { |node| text_field_of(node) }
    return nil unless form

    { action: form["action"].presence || profile_path_for_deletion, verb: verb_of(form),
      field: text_field_of(form)["name"], hidden: hidden_fields_of(form) }
  end

  def text_field_of(form)
    form.css("input").find { |input| input["name"] && !%w[hidden submit button checkbox password].include?(input["type"].to_s) }
  end

  def verb_of(form)
    (form.at_css("input[name=_method]")&.[]("value") || form["method"] || "post").downcase
  end

  def hidden_fields_of(form)
    form.css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }.except("_method", "authenticity_token")
  end

  # Sends the deletion request as the signed-in account. +confirmation+ :omit
  # leaves the confirmation field out; +extra+ adds forged parameters.
  def delete_account(confirmation: WORD, extra: {}, headers: {})
    form = discover_deletion_form
    params = form[:hidden].dup
    params[form[:field]] = confirmation unless confirmation == :omit
    public_send(form[:verb], form[:action], params: params.merge(extra), headers: headers)
  end

  def snapshot_of(user) = User.find_by(id: user.id)&.attributes

  # Texts of the alerts of the answer (a redirect is followed once).
  def alert_texts
    follow_redirect! if response.redirect?
    doc.css("[role=alert], [role=status]").map { |node| node.text.squish }.reject(&:empty?)
  end

  def refused?
    response.status.between?(400, 499) || (response.redirect? && !response.location.to_s.end_with?("/users/sign_in", "/"))
  end

  def locale_strings(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    node.is_a?(Hash) ? node.values.flat_map { |value| locale_strings(value) } : [ node.to_s.strip ]
  end

  def lead_open_party(user)
    party = create(:party, :ready)
    create(:party_membership, :game_master, party: party, user: user)
    party
  end

  def lead_closed_party(user)
    party = lead_open_party(user)
    Party.where(id: party.id).update_all(closed_at: Time.utc(2026, 9, 1, 8, 0, 0))
    party
  end

  def anonymised?(user)
    row = User.find_by(id: user.id)
    return false unless row

    row.pseudo == ANONYMOUS_PSEUDO && row.attributes.except("readable_id", "pseudo").values.none? { |v| v.to_s.downcase.include?(user.email.downcase) }
  end
end

RSpec.configure { |config| config.include AccountDeletionHelpers, type: :account_deletion }
