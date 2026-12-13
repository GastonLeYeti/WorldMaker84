require "rails_helper"

RSpec.describe BibleReaderComponent, type: :component do
  let(:chapter) { described_class::Chapter }
  let(:chapters) { [ chapter.new(title: "Le monde", body: "Une vallée de brume.", revealed: true), chapter.new(revealed: false) ] }

  subject(:node) { render_inline(described_class.new(chapters: chapters)) }

  it "shows the generated-text notice" do
    expect(node.at_css(".ds-bible__notice").text).to eq("Texte généré à partir du Pitch, relu par le MJ")
  end

  it "shows a revealed chapter in full" do
    expect(node.css("li").first.text).to include("Le monde", "Une vallée de brume.")
  end

  it "shows a locked chapter as a title and a padlock, never its text" do
    locked = node.css("li").last

    expect(locked.at_css("h3").text).to eq("Chapitre 2 · verrouillé")
    expect(locked.at_css("svg.ds-icon")).not_to be_nil
    expect(locked.css("p").map(&:text).join).not_to include("Le monde")
    expect(described_class::Chapter.new(revealed: false).title).to be_nil
  end

  it "shows an empty state for an empty bible" do
    expect(render_inline(described_class.new(chapters: [])).at_css(".ds-state--empty")).not_to be_nil
  end
end
