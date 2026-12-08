# Helpers for the sign-up and readable identifier specs. Nothing here names the
# pseudo or readable identifier columns: they are discovered, so that the
# developer picks the names.
#
# Contract asked of the developer (stated in the ticket comment):
# - the sign-up form carries exactly one more text field than e-mail and
#   passwords: the pseudo, posted as user[<pseudo column>];
# - the readable identifier is a column of users (distinct from the primary
#   key) whose value looks like "#GAN-1234";
# - drawing the four digits uses Ruby's global generator (Kernel#rand,
#   Random.rand, Array#sample...), so that Kernel.srand makes it reproducible.
module ReadableIdHelpers
  READABLE_ID_FORMAT = /\A#[A-Z]{3}-[0-9]{4}\z/
  PASSWORD = "correct horse battery staple".freeze

  # Name of the pseudo field of the sign-up form (nil when absent).
  def pseudo_field_name
    @pseudo_field_name ||= begin
      get "/users/sign_up"
      names = Nokogiri::HTML(response.body).css("form[action='/users'] input[name^='user[']").map { |input| input["name"][/user\[(\w+)\]/, 1] }
      (names - %w[email password password_confirmation]).first
    end
  end

  def register(pseudo:, email: "p#{SecureRandom.hex(4)}@example.com", extra: {})
    field = pseudo_field_name
    raise "the sign-up form has no pseudo field" unless field

    delete "/users/sign_out" # Devise signs the new account in: sign out before registering another one
    post "/users", params: { user: { email: email, password: PASSWORD, password_confirmation: PASSWORD, field => pseudo }.merge(extra) }
    User.find_by(email: email)
  end

  # The users column that holds the "#XYZ-1234" value of the given user.
  def readable_id_column(user)
    column, = user.attributes.find { |_, value| value.to_s.match?(/\A#.{3}-[0-9]{4}\z/) }
    column
  end

  def readable_id_of(user) = user[readable_id_column(user)]
end

RSpec.configure { |config| config.include ReadableIdHelpers, type: :readable_id }
