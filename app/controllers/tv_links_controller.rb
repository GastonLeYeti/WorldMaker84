# Game master actions on the TV link of a party: open, replace, extend, cut.
# Mutations over HTTP with CSRF; the party is loaded through the scope of
# PartyPolicy (404 for a stranger) and the game master role is checked by
# PartyPolicy#manage_tv_link?. The secret URL is returned once, on creation.
class TvLinksController < ApplicationController
  include PartyScoped

  before_action :authorize_management

  # GET /parties/:party_id/tv_link — whether a usable link exists and until
  # when. Never the URL, the secret or its digest (stored hashed).
  def show
    link = lifecycle.current
    render json: link.nil? ? { active: false } : { active: true, expires_at: link.expires_at.utc.iso8601 }
  end

  # POST /parties/:party_id/tv_link — opens the link, replacing any previous one.
  def create
    render_link(lifecycle.open)
  end

  # POST /parties/:party_id/tv_link/regenerate — same operation, explicit name.
  def regenerate
    render_link(lifecycle.open)
  end

  # POST /parties/:party_id/tv_link/extend — adds the extension to the deadline.
  def extend_lifetime
    link = lifecycle.extend_lifetime
    return render_not_found if link.nil?

    render json: { expires_at: link.expires_at.utc.iso8601 }
  end

  # DELETE /parties/:party_id/tv_link — cuts the link.
  def destroy
    lifecycle.cut
    head :no_content
  end

  private

  def authorize_management
    authorize party, :manage_tv_link?
  end

  def lifecycle = TvLinkLifecycle.new(party)

  def render_link(result)
    render json: { url: tv_screen_url_for(result), expires_at: result.link.expires_at.utc.iso8601 }
  end

  def tv_screen_url_for(result)
    tv_screen_url(slug: result.link.slug_for(result.secret))
  end
end
