# Guest list prepared at the creation of a party, read and emptied by the game
# master from the Partie tab. The party is loaded through PartyScoped (404 for
# a stranger) and PartyPolicy#update? reserves both actions to its game master
# (a player gets the same 404). The accounts go out through
# PublicAccountProjection only (pseudo and readable identifier, never an
# e-mail address).
class PreparedInviteesController < ApplicationController
  include PartyScoped

  before_action :authorize_game_master

  # GET /parties/:party_id/prepared_invitees
  def show
    render json: { prepared_invitees: listed_accounts }
  end

  # DELETE /parties/:party_id/prepared_invitees?readable_id=…: removes the
  # person from the list without inviting it; an identifier off the list
  # changes nothing.
  def destroy
    party.prepared_invitees.where(user_id: User.where(readable_id: readable_id_param).select(:id)).delete_all
    respond_to do |format|
      format.json { render json: { prepared_invitees: listed_accounts } }
      format.any { redirect_to gm_party_tab_path(party), notice: I18n.t("prepared_invitees.removed") }
    end
  end

  private

  def authorize_game_master
    authorize party, :update?
  end

  def listed_accounts
    PublicAccountProjection.call(party.prepared_invitee_accounts.where(deleted_at: nil).order(:pseudo, :id))
  end

  # A plain string only (never an array nor a hash).
  def readable_id_param
    value = params[:readable_id]
    value.is_a?(String) ? value.strip.upcase : nil
  end
end
