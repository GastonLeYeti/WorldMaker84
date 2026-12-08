# Helpers for the common header specs. The dashboard path is discovered: it is
# the target of the redirection that follows a successful sign-in.
#
# Contract asked of the developer (stated in the ticket comment): the common
# header of the pages outside a party is a `<header>` element (banner landmark)
# rendered for signed-in users only; the sign-out control is the form inside it.
module CommonHeaderHelpers
  PASSWORD = "correct horse battery staple".freeze

  def valid_password = PASSWORD

  def pseudo_attributes
    column = (User.column_names & %w[pseudo nickname username]).first
    column ? { column => "Gaston" } : {}
  end

  def create_account(email: "gaston@example.test")
    User.create!({ email: email, password: PASSWORD }.merge(pseudo_attributes))
  end

  # Sets a readable identifier on the account, whatever the column name.
  def give_readable_id(user, value)
    column = user.attributes.find { |_, v| v.to_s.match?(/\A#.{3}-[0-9]{4}\z/) }&.first
    raise "users has no readable identifier column" unless column

    # readable_id is attr_readonly: bypass the ActiveRecord write API on purpose.
    User.where(id: user.id).update_all(column => value)
    user.reload
  end

  def sign_in(user, remember: false)
    post "/users/sign_in", params: { user: { email: user.email, password: PASSWORD, remember_me: remember ? "1" : "0" } }
  end

  def dashboard_path(user)
    sign_in(user)
    path = URI(response.location.to_s).path
    delete "/users/sign_out"
    path
  end

  def header_node
    Nokogiri::HTML(response.body).at_css("header")
  end

  def logout_form(node = header_node)
    node&.css("form")&.find { |form| form["action"].to_s.end_with?("/users/sign_out") }
  end

  def flat_translations(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    node.is_a?(Hash) ? node.values.flat_map { |value| flat_translations(value) } : [ node.to_s.strip ]
  end
end

RSpec.configure { |config| config.include CommonHeaderHelpers, type: :common_header }
