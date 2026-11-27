# Public page of the TV screen, reached through the secret link. Read only:
# only GET is routed. Unknown, expired, cut and replaced links all get the
# same 404, which says nothing about the party.
class TvScreensController < ApplicationController
  # Public on purpose: the screen has no account; the secret is the credential.
  skip_before_action :authenticate_user!
  # No party resource is exposed by this skeleton, and none is loaded by id.
  skip_after_action :verify_authorized

  layout "tv_screen"

  before_action :set_headers

  def show
    @link = TvLink.find_usable_by_secret(secret_of(params[:slug]))
    render_not_found if @link.nil?
  end

  private

  # The date and the name before the secret are decorative and never read.
  def secret_of(slug) = slug.to_s.rpartition("-").last

  def set_headers
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
    response.headers["Cache-Control"] = "no-store"
  end
end
