# The access card: one card with a tab list (role tablist / tab / tabpanel), the
# current step of the selected tab and the flash messages of the request.
#
# Tabs are declared in TABS: one more entry adds one more tab and tabpanel and
# touches nothing else. « Se connecter » holds three steps (sign_in,
# forgot_password, reset_password), « Créer un compte » one (sign_up). The steps that are
# not current carry `hidden`, so that the `access-card` Stimulus controller can
# show « mot de passe oublié » without leaving the page, and the same markup
# works without JavaScript on the Devise routes.
#
# The card only displays: every decision (neutral message, lock, token) stays
# on the server.
class AccessCardComponent < ViewComponent::Base
  # `label` is a String, or a callable resolved at render time (locale loaded).
  Tab = Data.define(:key, :label) do
    def text = label.respond_to?(:call) ? label.call : label.to_s
  end

  TABS = [
    Tab.new(key: :sign_in, label: -> { I18n.t("access_card.tabs.sign_in") }),
    Tab.new(key: :sign_up, label: -> { I18n.t("access_card.tabs.sign_up") })
  ].freeze

  STEPS = %i[sign_in forgot_password reset_password sign_up].freeze

  # step:  the current step (one of STEPS)
  # tabs:  the tab list (TABS by default)
  # email: value redisplayed in the e-mail field of the current step
  # pseudo: value redisplayed in the pseudo field of the sign-up step
  # reset_password_token / minimum_password_length / errors: the reset step
  # notice / alert: flash messages, displayed inside the card
  # autofocus: focus the first field of the current step (never on a page that
  #   hosts the card among other content)
  # sign_in_href: where « back to sign in » leads without JavaScript (the hosting page
  #   when the card is hosted, the sign-in route otherwise)
  # heading_level: level of the step titles (2 when the hosting page has its own h1)
  def initialize(step:, tabs: TABS, email: nil, pseudo: nil, reset_password_token: nil, minimum_password_length: nil,
                 errors: nil, notice: nil, alert: nil, autofocus: false, heading_level: 1, sign_in_href: nil)
    raise ArgumentError, "unknown step #{step.inspect}" unless STEPS.include?(step.to_sym)

    @step = step.to_sym
    @tabs = tabs
    @email = email
    @pseudo = pseudo
    @reset_password_token = reset_password_token
    @minimum_password_length = minimum_password_length
    @errors = errors
    @notice = notice
    @alert = alert
    @autofocus = autofocus
    @heading_level = heading_level
    @sign_in_href = sign_in_href
    super()
  end

  private

  def selected_tab
    @tabs.find { |tab| steps_for(tab).include?(@step) } || @tabs.first
  end

  def selected?(tab) = tab == selected_tab

  # Steps displayed in the panel of +tab+. The sign-in tab holds its three
  # steps (only the reset step alone when the reset link is followed); a tab
  # unknown to the card has no step.
  def steps_for(tab)
    case tab.key.to_sym
    when :sign_in then @step == :reset_password ? [ :reset_password ] : %i[sign_in forgot_password]
    when :sign_up then [ :sign_up ]
    else []
    end
  end

  def tab_id(tab) = "access-tab-#{tab.key}"

  def panel_id(tab) = "access-panel-#{tab.key}"

  # Messages shown above the panels, always at the same place. Errors of the
  # reset token are not tied to a field, they are shown here too.
  def messages
    list = []
    list << { tone: :notice, text: @notice } if @notice.present?
    list << { tone: :alert, text: @alert } if @alert.present?
    token_errors.each { |text| list << { tone: :alert, text: text } }
    list
  end

  def token_errors
    @errors ? @errors.full_messages_for(:reset_password_token) : []
  end

  def step_options(step)
    { current: step == @step, autofocus: @autofocus && step == @step, heading_level: @heading_level }
  end

  def step_component(step)
    case step
    when :sign_in then AccessCard::SignInStepComponent.new(email: (@email unless @step == :sign_up), **step_options(step))
    when :forgot_password then AccessCard::ForgotPasswordStepComponent.new(email: (@email unless @step == :sign_up), errors: @errors, back_href: @sign_in_href, **step_options(step))
    when :sign_up
      AccessCard::SignUpStepComponent.new(pseudo: @pseudo, email: (@email if @step == :sign_up), errors: @errors,
                                          minimum_password_length: @minimum_password_length, **step_options(step))
    when :reset_password
      AccessCard::ResetPasswordStepComponent.new(reset_password_token: @reset_password_token,
                                                 minimum_password_length: @minimum_password_length,
                                                 errors: @errors, **step_options(step))
    end
  end
end
