require "rails_helper"

# Developer tests of the access card components (the acceptance specs
# live in spec/requests/access_card).
RSpec.describe "Access card components", type: :component do
  describe AccessCardComponent do
    it "selects the tab that owns the current step and shows that step only" do
      html = render_inline(described_class.new(step: :forgot_password))

      expect(html.css("[role=tab][aria-selected=true]").map { |tab| tab["data-tab-key"] }).to eq([ "sign_in" ])
      expect(html.css("[data-step]:not([hidden])").map { |step| step["data-step"] }).to eq([ "forgot_password" ])
      expect(html.css("[data-step][hidden]").map { |step| step["data-step"] }).to eq([ "sign_in", "sign_up" ])
    end

    it "renders the reset step alone, with the token in a hidden field" do
      html = render_inline(described_class.new(step: :reset_password, reset_password_token: "abc"))

      expect(html.css("[data-step]:not([hidden])").map { |step| step["data-step"] }).to eq([ "reset_password" ])
      expect(html.at_css("input[type=hidden][name='user[reset_password_token]']")["value"]).to eq("abc")
    end

    it "rejects an unknown step" do
      expect { described_class.new(step: :unknown) }.to raise_error(ArgumentError, /unknown step/)
    end

    it "shows each flash message in the card, a notice as a status and an alert as an alert" do
      html = render_inline(described_class.new(step: :sign_in, notice: "Bien reçu", alert: "Oups"))

      expect(html.css("[data-access-message][role=status]").map { |node| node.text.squish }).to eq([ "Bien reçu" ])
      expect(html.css("[data-access-message][role=alert]").map { |node| node.text.squish }).to eq([ "Oups" ])
    end

    it "gives a tab its panel, hidden when another tab is selected" do
      probe = AccessCardComponent::Tab.new(key: :probe, label: "Probe")
      html = render_inline(described_class.new(step: :sign_in, tabs: described_class::TABS + [ probe ]))

      panel = html.at_css("[role=tabpanel][aria-labelledby='access-tab-probe']")
      expect(panel).to have_attribute("hidden")
      expect(html.at_css("[role=tab][data-tab-key=probe]")["aria-controls"]).to eq(panel["id"])
    end

    it "never moves the focus on its own unless asked (it can sit among other content on a landing page)" do
      expect(render_inline(described_class.new(step: :sign_in)).css("[autofocus]")).to be_empty
      expect(render_inline(described_class.new(step: :sign_in, autofocus: true)).css("[autofocus]").size).to eq(1)
    end
  end

  describe FieldComponent do
    it "links an error to the input and marks it invalid" do
      html = render_inline(described_class.new(name: "pw", label: "Mot de passe", hint: "Aide", error: "Trop court"))
      input = html.at_css("input")

      expect(input["aria-invalid"]).to eq("true")
      expect(input["aria-describedby"].split).to eq([ "field-pw-hint", "field-pw-error" ])
      expect(html.at_css("#field-pw-error").text).to eq("Trop court")
    end
  end

  describe AuthVisualComponent do
    it "is decorative and carries no interactive element" do
      html = render_inline(described_class.new)

      expect(html.at_css("[data-auth-visual]")["aria-hidden"]).to eq("true")
      expect(html.css("a, button, input")).to be_empty
    end
  end
end
