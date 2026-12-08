# The global skill pool is readable by any signed-in account and writable by
# nobody: no administration role exists in V1, so create?, update? and
# destroy? keep the base policy's denial.
class SkillPolicy < ApplicationPolicy
  def index? = signed_in?
  def show? = signed_in?

  # The whole pool for any signed-in account, the same whatever its universe;
  # nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.all
    end
  end

  private

  def signed_in? = !user.nil?
end
