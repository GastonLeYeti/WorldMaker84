require "rails_helper"

# Acceptance (ticket "Statut de génération d'une partie", labels of fr.yml):
# the label a screen gets from `Party#status_label` is the French one. The
# existing status spec only checks that the keys exist in fr.yml; the helper
# currently falls back on the humanized English key ("Generating").
RSpec.describe "Party#status_label", type: :party_generation_status do
  PartyGenerationStatusHelpers::EXPECTED_LABELS.each do |name, label|
    it "is « #{label} » for a party #{name}" do
      party = FactoryBot.build(:party, name: "Table", status: status_key(name))

      expect(party.status_label).to eq(label)
    end
  end
end
