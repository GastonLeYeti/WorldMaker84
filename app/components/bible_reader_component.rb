# Reader of the bible of a party: revealed chapters in full, locked chapters
# as a title with a padlock and no text (the server never sends a locked
# chapter's body). The notice « Texte généré à partir du Pitch, relu par le
# MJ » stays discreetly above the chapters (decision 7).
class BibleReaderComponent < ViewComponent::Base
  Chapter = Data.define(:title, :body, :revealed)

  def initialize(chapters:, scope: "bible")
    @chapters = chapters
    @scope = scope
    super()
  end

  attr_reader :chapters

  def chapter_id(index) = "#{@scope}-chapter-#{index}"
end
