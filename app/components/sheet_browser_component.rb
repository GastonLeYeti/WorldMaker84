# The sheets of the table in two views, compact list (default) and carousel,
# with a switch whose choice is remembered locally by the browser (decision 5):
# the sheet-view Stimulus controller keeps it in localStorage, no server
# setting. Without JavaScript the list stays.
class SheetBrowserComponent < ViewComponent::Base
  VIEWS = %w[list carousel].freeze

  def initialize(summaries:, scope: "sheets")
    @summaries = summaries
    @scope = scope
    super()
  end

  attr_reader :summaries, :scope

  def options = VIEWS.map { |view| [ view, t("library_sheet.sheets.#{view}") ] }
end
