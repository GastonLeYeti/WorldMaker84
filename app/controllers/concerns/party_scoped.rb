# Shared, mandatory mechanism for every controller routed under
# /parties/:party_id. It is the only way a party resource is loaded:
#
# - the party of the URL is found through policy_scope(Party), so a party the
#   user does not belong to is indistinguishable from an unknown one (404);
# - show? is authorized on it, which also satisfies ApplicationController's
#   forced-authorization check;
# - the member's role comes from PartyMembership, never from the request;
# - every child resource is searched inside that party only;
# - a closed party is read-only: any request other than GET/HEAD is refused
#   (403) before the action runs, for every role. A controller that must answer
#   such a request itself opts out by name with `skip_before_action
#   :refuse_mutation_on_closed_party` and a comment saying why.
module PartyScoped
  extend ActiveSupport::Concern

  included do
    # Routes nested under /parties/:party_id always carry the id. An action
    # routed outside that scope has no party to load: `party` stays nil and
    # `party_scoped` refuses to run, so nothing is ever served unscoped.
    before_action :load_party, if: -> { params.key?(:party_id) }
    before_action :refuse_mutation_on_closed_party, if: -> { params.key?(:party_id) }
    helper_method :party, :current_party_role if respond_to?(:helper_method)
  end

  # The party of the URL, already restricted to the current user's parties.
  def party
    @party
  end

  # Role key of the current user in the party of the URL ("gm" or "player").
  def current_party_role
    @current_party_role
  end

  # Relation of +model+ restricted to the party of the URL. Always use it to
  # look a child resource up: `party_scoped(Npc).find(params[:id])`.
  def party_scoped(model)
    raise ArgumentError, "no party loaded: route the action under /parties/:party_id" if party.nil?

    model.where(party_id: party.id)
  end

  private

  def load_party
    @party = policy_scope(Party).find(params[:party_id])
    authorize @party, :show?
    @current_party_role = @party.role_of(current_user)
  end

  def refuse_mutation_on_closed_party
    head :forbidden if party.closed? && !request.get? && !request.head?
  end
end
