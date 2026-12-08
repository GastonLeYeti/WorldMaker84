# "Archives" history: the closed parties of the signed-in user, in any role.
# Read-only on purpose: an archived party offers no action here. `parties` is
# the server-side reading `Party.archived_for(user)`; `roles` maps a party id to
# the role key of the user in it.
class ArchivesComponent < ViewComponent::Base
  def initialize(parties:, roles:)
    @parties = parties
    @roles = roles
    super()
  end

  attr_reader :parties

  def role_label(party) = t("party_roles.#{@roles.fetch(party.id)}")

  def closed_on(party) = t("archives.closed_on", date: l(party.closed_at.utc.to_date))
end
