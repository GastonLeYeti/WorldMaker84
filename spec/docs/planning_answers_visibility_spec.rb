require "rails_helper"

# Acceptance spec of the server read of the Planning, criterion 7: the rule on
# the visibility of attendance answers is decided and written in docs/.
RSpec.describe "Documentation of the visibility of attendance answers" do
  let(:planning_doc) { Rails.root.join("docs/planning-et-seances.md").read }
  let(:open_points_doc) { Rails.root.join("docs/points-ouverts.md").read }

  # Body of the "### Répondre à une séance" section, up to the next heading.
  let(:answer_section) { planning_doc[/^### Répondre à une séance\n(.*?)(?=^#)/m, 1].to_s }

  # Bullets / paragraphs of the section (blank-line or bullet separated).
  def statements_of(section) = section.split(/\n(?=- |\n)/).map(&:strip).reject(&:empty?)

  it "states in « Répondre à une séance » that every member of the table sees who answered what, marked [TRANCHÉ]" do
    rule = statements_of(answer_section).find { |statement| statement.match?(/répondu quoi/) }

    expect(answer_section).not_to be_empty
    expect(rule).to be_present
    expect(rule).to include("[TRANCHÉ]")
    expect(rule).to match(/MJ/).and match(/joueurs/)
  end

  it "no longer carries an [À VALIDER] mention on that subject" do
    undecided = statements_of(answer_section).select { |statement| statement.include?("[À VALIDER]") }

    expect(undecided.grep(/répondu quoi|décompte|nominatif|agrégat/)).to be_empty
  end

  it "no longer lists « Visibilité des réponses de présence » in docs/points-ouverts.md" do
    expect(open_points_doc).not_to include("Visibilité des réponses de présence")
  end
end
