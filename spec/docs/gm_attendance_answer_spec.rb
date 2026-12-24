require "rails_helper"

# The rules of the game master's own attendance answer are written in
# docs/planning-et-seances.md: section « Répondre à une séance » and table of
# « Écrans concernés ».
RSpec.describe "Documentation of the attendance answer of the game master" do
  let(:planning_doc) { Rails.root.join("docs/planning-et-seances.md").read }
  let(:answer_section) { planning_doc[/^### Répondre à une séance\n(.*?)(?=^#)/m, 1].to_s }
  let(:screens_section) { planning_doc[/^## Écrans concernés\n(.*?)(?=^#)/m, 1].to_s }

  # Bullets of the answer section, each on a single line.
  let(:statements) { answer_section.split(/\n(?=- )/).map(&:squish) }

  # Row of the screens table whose first cell is +name+.
  def screen_row(name) = screens_section.lines.find { |line| line.start_with?("| **#{name}**") }.to_s

  it "states that the game master answers like a player and is present by default" do
    expect(statements).to include(match(/MJ répond.*comme un joueur/).and(match(/présent/)).and(match(/par défaut/)))
  end

  it "states that the interface offers to cancel the session when he is absent, otherwise kept with his absence visible" do
    expect(answer_section.squish).to match(/absent.*propose.*annuler/).and match(/maintenue|conservée/).and match(/absence.*visible/)
  end

  it "states, marked [TRANCHÉ], that he is present by default again when the date or the hour changes" do
    expect(statements).to include(match(/\[TRANCHÉ\]/).and(match(/date/)).and(match(/heure/)).and(match(/MJ.*présent/)))
  end

  it "mentions the answer of the game master on the Planning and on his Partie tab" do
    [ "Planning", "Onglet Partie (MJ)" ].each do |screen|
      expect(screen_row(screen)).to match(/réponse du MJ/i), "the row of « #{screen} » does not mention « réponse du MJ »"
    end
  end
end
