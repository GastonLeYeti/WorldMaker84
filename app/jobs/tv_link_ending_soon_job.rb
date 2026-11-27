# Signals "the TV mode ends in 1 hour" for the deadline it was scheduled for.
# A link cut, replaced or prolonged since then makes the job a no-op.
class TvLinkEndingSoonJob < ApplicationJob
  def perform(link_id, deadline)
    link = TvLink.find_by(id: link_id)
    return unless link&.usable? && link.expires_at.to_i == deadline

    TvLinkSchedule.announce_ending(link)
  end
end
