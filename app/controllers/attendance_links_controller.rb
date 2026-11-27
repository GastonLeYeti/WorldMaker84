# Public answer link of a session e-mail. Without account and without session:
# the secret of the URL is the only credential, and it authorizes recording
# the answer it carries, once, before the session starts. It never signs
# anybody in, nor changes the session of a visitor already signed in.
#
# GET only shows a confirmation form: mail clients and link scanners prefetch
# the URLs of an e-mail, which must not consume the link. POST (with CSRF)
# records the answer. Unknown, forged, expired, consumed and orphan links all
# get the very same page, which names no party, session nor member.
class AttendanceLinksController < ApplicationController
  # Public on purpose: the link is followed from an e-mail, without account.
  skip_before_action :authenticate_user!
  # No resource is loaded by id nor through a user: the link is the authorization.
  skip_after_action :verify_authorized

  layout "attendance_link"

  before_action :set_headers

  # GET /seances/reponse/:token
  def show
    link = GameSessionResponseToken.find_usable(params[:token])
    return render_invalid if link.nil?

    @token = params[:token]
    @answer = link.status
  end

  # POST /seances/reponse/:token
  def create
    @answer = GameSessionResponseToken.redeem(params[:token])
    return render_invalid if @answer.nil?

    render :recorded
  end

  private

  def render_invalid
    render :invalid, status: :not_found
  end

  def set_headers
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
    response.headers["Cache-Control"] = "no-store"
  end
end
