require "rails_helper"

# Developer tests of the design system base components (ticket "Intégrer les
# tokens du design system v2"): accessible name, real controls, states.
RSpec.describe "Design system base components", type: :component do
  describe IconButtonComponent do
    it "renders a real button named by its aria-label" do
      node = render_inline(described_class.new(label: "Ajouter", icon: :plus)).at_css("button")

      expect(node["aria-label"]).to eq("Ajouter")
      expect(node["class"]).to include("ds-icon-button")
      expect(node.at_css("svg")["aria-hidden"]).to eq("true")
    end

    it "fails to render without an accessible name" do
      expect { described_class.new(label: "", icon: :plus) }.to raise_error(ArgumentError, /accessible label/)
      expect { described_class.new(label: nil, icon: :plus) }.to raise_error(ArgumentError)
    end
  end

  describe ButtonComponent do
    it "renders each variant as a real button" do
      ButtonComponent::VARIANTS.each do |variant|
        node = render_inline(described_class.new(variant: variant).with_content("Texte")).at_css("button")

        expect(node["class"]).to include("ds-button--#{variant}")
        expect(node.text).to eq("Texte")
      end
    end

    it "renders a link when given a destination, and a disabled button when disabled" do
      link = render_inline(described_class.new(href: "/x").with_content("Aller")).at_css("a[href='/x']")
      disabled = render_inline(described_class.new(href: "/x", disabled: true).with_content("Aller")).at_css("button[disabled]")

      expect(link).not_to be_nil
      expect(disabled).not_to be_nil
    end

    it "rejects an unknown variant" do
      expect { described_class.new(variant: :fancy) }.to raise_error(ArgumentError)
    end
  end

  describe FieldComponent do
    it "links the input to its label with for/id and to its hint" do
      html = render_inline(described_class.new(name: "email", label: "E-mail", hint: "Aide"))

      expect(html.at_css("label[for='field-email']").text).to eq("E-mail")
      expect(html.at_css("input#field-email")["aria-describedby"]).to eq("field-email-hint")
    end
  end

  describe SwitchComponent do
    it "is a checkbox linked to its label, reflecting its state" do
      html = render_inline(described_class.new(name: "mail", label: "Courriel", checked: true))

      checkbox = html.at_css("input[type=checkbox]#switch-mail")
      expect(checkbox["checked"]).not_to be_nil
      expect(html.at_css("label[for='switch-mail']").text.strip).to eq("Courriel")
    end
  end

  describe SegmentedComponent do
    it "announces the selected segment and only that one" do
      html = render_inline(described_class.new(label: "Vue", selected: "list", options: [ [ "cards", "Cartes" ], [ "list", "Liste" ] ]))

      expect(html.at_css("[role=group]")["aria-label"]).to eq("Vue")
      expect(html.css("button").map { |b| [ b.text, b["aria-pressed"] ] }).to eq([ [ "Cartes", "false" ], [ "Liste", "true" ] ])
    end
  end

  describe CardComponent do
    it "marks the selected state without any inline style" do
      node = render_inline(described_class.new(selected: true).with_content("x")).at_css("section")

      expect(node["class"]).to include("ds-card--selected")
      expect(node["data-selected"]).to eq("true")
      expect(node["style"]).to be_nil
    end
  end

  describe "chips and status badges" do
    it "carry their meaning in text" do
      chip = render_inline(ChipComponent.new(tone: :danger).with_content("CHA −1")).at_css(".ds-chip--danger")
      badge = render_inline(StatusBadgeComponent.new(tone: :success).with_content("Prête")).at_css(".ds-status-badge--success")

      expect(chip.text).to eq("CHA −1")
      expect(badge.text).to eq("Prête")
    end
  end
end
