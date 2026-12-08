# Secrets travelling in the path of a request (/tv/:slug for a TV link,
# /seances/reponse/:token for an attendance link) are not covered by the
# parameter filter: the request logger would print them. Replace the whole
# segment in the logged path.
module TvSecretLogFilter
  SECRET_PATHS = %r{\A(/tv/|/seances/reponse/)[^/?]+}

  def filtered_path
    super.sub(SECRET_PATHS, '\1[FILTERED]')
  end
end

ActiveSupport.on_load(:action_dispatch_request) { prepend TvSecretLogFilter }
