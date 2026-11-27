require "rails_helper"

# Acceptance (ticket "Protection CSRF garantie sur toute mutation"): the way
# for the React island and Stimulus to send the CSRF token with a JSON request
# is documented in docs/architecture.md or docs/securite.md.
RSpec.describe "CSRF documentation" do
  let(:documents) { %w[docs/architecture.md docs/securite.md].map { |path| Rails.root.join(path).read } }

  it "names the X-CSRF-Token header to send with a JSON mutation" do
    expect(documents.join).to match(/X-CSRF-Token/i)
  end

  it "says where the island and Stimulus read the token (csrf-token meta tag)" do
    expect(documents.join).to match(/csrf-token|csrf_meta_tags/i)
  end

  it "keeps the [OBLIGATOIRE] CSRF rule of docs/securite.md unchanged" do
    expect(Rails.root.join("docs/securite.md").read).to include(
      "**[OBLIGATOIRE]** La protection CSRF doit rester active sur l'ensemble des actions de mutation, y compris les actions d'édition de carte ou de référentiel appelées en arrière-plan (format JSON/AJAX)."
    )
  end
end
