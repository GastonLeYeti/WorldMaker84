# Deletes the expired presence rows (subscriptions of crashed processes) and
# tells the table when a member or the TV went offline because of it.
class PresenceReaperJob < ApplicationJob
  queue_as :default

  def perform = PartyPresence.reap!
end
