# Headless policy of the Profile page. The page always concerns the signed-in
# account itself (no account identifier in the path), so the only rule is that
# an account is signed in; it is never derived from a request parameter.
class ProfilePolicy < ApplicationPolicy
  def show? = user.present?
  def update? = user.present?
  def destroy? = user.present?
end
