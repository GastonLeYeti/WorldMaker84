# Base policy: everything is denied by default. Business policies inherit from
# it and open up one action at a time, always from the user's role in the
# party (PartyMembership), never from a request parameter.
class ApplicationPolicy
  attr_reader :user, :record

  # `user` may be nil (anonymous visitor): the base policy denies in that case too.
  def initialize(user, record)
    @user = user
    @record = record
  end

  def index? = false
  def show? = false
  def create? = false
  def new? = create?
  def update? = false
  def edit? = update?
  def destroy? = false

  # Base scope: resolves to no record. Business scopes override `resolve` and
  # must narrow from the user's memberships.
  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      scope.none
    end
  end
end
