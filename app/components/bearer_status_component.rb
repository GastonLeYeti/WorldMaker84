# Status of the bearer of an object when its restriction was tightened: a
# signal only, with no automatic consequence (decision 19). The game master
# decides what follows, so the component carries no action. The server says
# whether the bearer still meets the restriction.
class BearerStatusComponent < ViewComponent::Base
  def initialize(bearer:, compliant:)
    @bearer = bearer
    @compliant = compliant
    super()
  end

  def call
    tag.p(class: "ds-bearer-status") do
      safe_join([ tag.span(t("library_sheet.bearer.holds", name: @bearer), class: "ds-bearer-status__who"),
                  render(StatusBadgeComponent.new(tone: @compliant ? :success : :warning)) { status_text },
                  (tag.span(t("library_sheet.bearer.note"), class: "ds-bearer-status__note") unless @compliant) ].compact)
    end
  end

  private

  def status_text
    t(@compliant ? "library_sheet.bearer.compliant" : "library_sheet.bearer.non_compliant")
  end
end
