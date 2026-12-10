# Card of a party in a list of the dashboard: a link to the "Partie" tab of the
# party for the role of the user on it. Fixed height whatever the status: the
# status is written in words (badge) and the variable part sits in a reserved
# footer slot, it never pushes the card.
#
# `meta` is the line under the name, already computed by the server (player
# count, game master); the card computes nothing.
class PartyCardComponent < ViewComponent::Base
  STATUS_TONES = { "generating" => :accent, "ready" => :success, "failed" => :danger }.freeze
  INITIAL_WORD_SEPARATOR = /[\s'’]+/

  def initialize(party:, role:, meta: nil)
    @party = party
    @role = role.to_s
    @meta = meta
    super()
  end

  attr_reader :party, :meta

  # "Partie" tab of the party for the role of the user (TabRegistry).
  def href = TabRegistry.find(:party, @role).path_for(party)

  def status_tone = STATUS_TONES.fetch(party.status)

  # Decorative initial of the party name (the name is written next to it): the
  # first letter of its last word, elided article included ("d'Ombrelieu" gives
  # "O"), so that names opening with an article do not all show the same letter.
  def initial = party.name.to_s.split(INITIAL_WORD_SEPARATOR).reject(&:empty?).last.to_s.each_grapheme_cluster.first.to_s.upcase

  def failed? = party.failed?
end
