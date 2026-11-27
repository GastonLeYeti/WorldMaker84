# Closes the screens of a link at its deadline. A link cut, replaced or
# prolonged since the job was scheduled is left alone.
class TvLinkExpiryJob < ApplicationJob
  def perform(link_id, deadline)
    link = TvLink.find_by(id: link_id)
    return unless link && link.revoked_at.nil? && link.expires_at.to_i == deadline && link.expires_at <= Time.current

    link.update!(revoked_at: Time.current)
    TvLinkSchedule.disconnect(link)
  end
end
