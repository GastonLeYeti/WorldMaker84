require "rails_helper"
require "open3"
require "json"

# Acceptance (ticket "Écran Inscription : onglet « Créer un compte »"): the
# three letters of the browser preview are those the server attributes, limit
# cases included. The preview function (app/frontend/lib/readableIdPreview.js,
# export `readableIdPreview`) is run with Node on each pseudo, then the account
# is really registered and its readable identifier read back.
RSpec.describe "Readable identifier preview and server parity", type: :request do
  include AccessPanelHelpers
  include SignUpTabHelpers

  def preview_module_path = Rails.root.join("app/frontend/lib/readableIdPreview.js").to_s

  # Preview computed by the browser function, run under Node.
  def browser_preview(pseudo)
    script = "import(process.argv[1]).then((m) => console.log(JSON.stringify(m.readableIdPreview(process.argv[2]))))"
    output, status = Open3.capture2e("node", "--input-type=commonjs", "-e", script, preview_module_path, pseudo)
    raise "node failed: #{output}" unless status.success?

    JSON.parse(output.lines.last)
  end

  def server_letters(pseudo)
    submit_sign_up(pseudo: pseudo, email: "parity#{SecureRandom.hex(4)}@example.com")
    user = User.order(:id).last
    user.attributes.values.grep(String).find { |value| value.match?(/\A#[A-Z]{3}-[0-9]{4}\z/) }[1, 3]
  end

  [ "Gaston", "A", "Al", "42", "Éloïse", "jean luc", "🐉🔥🐲" ].each do |pseudo|
    it "gives, for « #{pseudo} », the letters the server attributes" do
      expect(browser_preview(pseudo)).to eq("##{server_letters(pseudo)}-????")
    end
  end
end
