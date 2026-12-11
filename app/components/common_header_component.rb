# Common header of the pages outside a party (docs/design-system-worldmaker84.md,
# section 5): wordmark, navigation, link to the profile (generated avatar and
# readable identifier of the account) and the sign-out button. Rendered for a signed-in user only.
#
# - The navigation lists the pages that exist; an entry is added here when its
#   page is delivered, so that no link leads nowhere.
# - Sign-out is a `button_to`: a form posted with `_method=delete` and the CSRF
#   token, never a GET link nor a bare DELETE request.
# - Only the readable identifier is shown, never the e-mail address.
class CommonHeaderComponent < ViewComponent::Base
  NavEntry = Struct.new(:key, :label, :path)

  # `active` is the key of the navigation entry of the current page.
  def initialize(user:, active: nil)
    @user = user
    @active = active&.to_sym
    super()
  end

  attr_reader :user

  def readable_id = user.readable_id

  def profile_path = helpers.profile_path

  def sign_out_path = helpers.destroy_user_session_path

  def home_path = helpers.dashboard_path

  def entries
    [ NavEntry.new(:tables, t("common_header.nav.tables"), helpers.dashboard_path),
      NavEntry.new(:planning, t("common_header.nav.planning"), PlanningsController::PATH) ]
  end

  def active?(entry) = entry.key == @active

  def entry_classes(entry)
    class_names("ds-header__link", "ds-header__link--active": active?(entry))
  end
end
