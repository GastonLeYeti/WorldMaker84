# Existence check of a readable identifier (step « Joueurs » of the creation
# of a party): any signed-in account, never a visitor.
class AccountLookupPolicy < ApplicationPolicy
  def show? = user.present?
end
