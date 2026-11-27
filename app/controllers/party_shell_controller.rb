# Base of every tab page of a party. It loads the party through the scoped
# mechanism (PartyScoped: a foreign party is a 404), renders inside the
# party_shell layout (rail + content frame) and refuses a page that the
# contextual role of the member may not see.
#
# A page controller declares its registry entry:
#
#   class SheetsController < PartyShellController
#     shell_tab :sheets
#   end
#
# The roles allowed on the page are those of the entry: the role is read from
# PartyMembership, never from the request, and a role outside the list is
# refused exactly like an unknown resource. A page without a declared entry is
# refused to every role (fail-closed) by raising UndeclaredTab.
class PartyShellController < ApplicationController
  include PartyScoped

  layout "party_shell"

  # Raised when a page forgets to declare its registry entry (programming error).
  class UndeclaredTab < StandardError; end

  class_attribute :shell_tab_key, instance_accessor: false

  helper_method :shell_active_tab, :combat_mode?

  before_action :authorize_shell_tab

  # Declares the registry entry (key) shown as active on this page.
  def self.shell_tab(key)
    self.shell_tab_key = key.to_sym
  end

  private

  # Registry key declared by the page, nil when it declares none (refused).
  def shell_active_tab = self.class.shell_tab_key

  # Combat mode is decided by the combat feature, not by this shell: false
  # until it ships.
  def combat_mode? = false

  def authorize_shell_tab
    key = shell_active_tab
    raise UndeclaredTab, "#{self.class.name} must declare its registry entry with `shell_tab`" if key.nil?
    return if TabRegistry.find(key, current_party_role)

    raise Pundit::NotAuthorizedError, "tab #{key} is not available to the role #{current_party_role}"
  end
end
