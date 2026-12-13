# Reader of the bible of a party: revealed chapters in full, locked chapters
# as « Chapitre N · verrouillé » with a padlock, no title and no text (the
# server never sends the title nor the body of an unrevealed chapter). The notice « Texte généré à partir du Pitch, relu par le
# MJ » stays discreetly above the chapters (decision 7).
class BibleReaderComponent < ViewComponent::Base
  # A locked chapter has neither title nor body: the server never sends them.
  Chapter = Data.define(:title, :body, :revealed) do
    def initialize(title: nil, body: nil, revealed: false) = super
  end

  def initialize(chapters:, scope: "bible")
    @chapters = chapters
    @scope = scope
    super()
  end

  attr_reader :chapters

  def locked_title(index) = t("library_sheet.bible.locked", number: index + 1)

  def chapter_id(index) = "#{@scope}-chapter-#{index}"
end
