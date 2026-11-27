require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Aligner le nom des bases de développement sur wm84_<env>_<worktree>
# et durcir bin/dev / bin/doctor (DATABASE_URL, PORT)".
# Checks what can be checked automatically in docs/environnement-dev.md; the
# quality of each description (role, default value) is reviewed by a human.
RSpec.describe "docs/environnement-dev.md", :dev_environment do
  # Paragraphs of the document (blocks separated by blank lines).
  def paragraphs
    document.split(/\n\s*\n/)
  end

  # Content of the document.
  def document
    File.read(File.join(DevEnvironment::REPO_ROOT, "docs/environnement-dev.md"), encoding: "UTF-8")
  end

  context "given docs/environnement-dev.md after the ticket, when bin/setup, bin/doctor, WORKTREE_SLUG, " \
          "DATABASE_NAME_FORMAT, PORT and DATABASE_URL are searched" do
    %w[bin/setup bin/doctor WORKTREE_SLUG DATABASE_NAME_FORMAT PORT DATABASE_URL].each do |term|
      it "then #{term} is described" do
        expect(document).to match(/(?<![A-Z_])#{Regexp.escape(term)}(?![A-Z_])/)
      end
    end

    it "then each variable is given its default value" do
      %w[WORKTREE_SLUG DATABASE_NAME_FORMAT PORT].each do |variable|
        described = paragraphs.select { |paragraph| paragraph.match?(/(?<![A-Z_])#{variable}(?![A-Z_])/) }

        expect(described.join("\n")).to match(/défaut|default|vide/i), "no default value given for #{variable}"
      end
    end

    it "then DATABASE_URL is documented as carrying no database name" do
      described = paragraphs.select { |paragraph| paragraph.include?("DATABASE_URL") }.join("\n")

      expect(described).to match(/nom de (la )?base/i)
      expect(described).to match(/sans|jamais|ne doit pas|interdit|refus/i)
    end

    it "then the format wm84_<env>_<worktree> is still stated, without dated tag nor history" do
      expect(document).to include("wm84_<env>_<worktree>")
      expect(document).not_to match(%r{\b(AJOUT|AJOUTÉ|RÉVISÉ|MODIFIÉ|TRANCHÉ|MAJ)\s+\d{1,2}/\d{1,2}}i)
      expect(document).not_to match(/version précédente|auparavant|anciennement/i)
    end
  end
end
