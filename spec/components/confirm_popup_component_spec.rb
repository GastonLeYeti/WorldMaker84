require "rails_helper"

# Developer tests of the confirmation popup shared by the cancellation, the
# deletion and the closing of a party: markup contract (the behaviour of the
# popup in a browser is checked by hand).
RSpec.describe ConfirmPopupComponent, type: :component do
  let(:party) { Party.instantiate("id" => 7, "name" => "Les Brumes d'Ys", "status" => "ready") }

  %i[cancel delete close].each do |action|
    describe "for #{action}" do
      subject(:node) { render_inline(described_class.for(action, party: party)) }

      it "wires the dialog and the confirmation form to Stimulus" do
        expect(node.at_css("[data-controller='dialog confirm-popup']")).not_to be_nil
        expect(node.at_css("button.ds-button--danger[data-action='dialog#open']").text.squish).to eq(I18n.t("parties.#{action}.button"))
        expect(node.at_css("dialog.ds-popup[aria-modal='true'][aria-labelledby='confirm-#{action}-title-7']")).not_to be_nil
        expect(node.at_css("dialog h2").text).to eq(I18n.t("parties.#{action}.dialog.title"))
      end

      it "gives the focus back to the opener and resets the form when the dialog closes (Escape included)" do
        expect(node.at_css("dialog")["data-action"]).to eq("close->dialog#restoreFocus close->confirm-popup#reset")
      end

      it "posts to the action of the server and keeps a live region for its refusal" do
        expect(node.at_css("form")["action"]).to eq("/parties/7/#{{ cancel: 'cancel', delete: 'delete', close: 'close' }[action]}")
        expect(node.at_css("[role=alert]")).not_to be_nil
        expect(node.css("button[type=submit]").map { |b| b.text.squish }).to eq([ I18n.t("parties.#{action}.dialog.confirm") ])
      end
    end
  end

  describe "the closing variant" do
    subject(:node) { render_inline(described_class.for(:close, party: party)) }

    it "lists the consequences and asks the name of the party again, tied to the live region" do
      expect(node.css(".ds-popup__list li").size).to eq(4)
      input = node.at_css("input[name=name_confirmation]")

      expect(input["aria-describedby"]).to include(node.at_css("[role=alert]")["id"])
      expect(node.at_css("label[for='#{input['id']}']").text).to include(party.name)
    end
  end

  describe "the cancellation and deletion variants" do
    it "ask nothing to type and list no consequence" do
      %i[cancel delete].each do |action|
        node = render_inline(described_class.for(action, party: party))

        expect(node.at_css("input")).to be_nil
        expect(node.at_css(".ds-popup__list")).to be_nil
      end
    end
  end
end
