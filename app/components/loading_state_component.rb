# Loading state: a skeleton that has the shape of the content to come, never a
# lone spinner. The region is busy (aria-busy) and names itself for assistive
# technology; the pulse stops under prefers-reduced-motion.
class LoadingStateComponent < ViewComponent::Base
  # +rows+: number of skeleton lines.
  def initialize(rows: 3)
    @rows = rows.clamp(1, 12)
    super()
  end

  def call
    tag.div(class: "ds-state ds-state--loading ds-card", role: "status", "aria-busy": "true") do
      safe_join([ tag.span(t("library_sheet.state.loading"), class: "ds-visually-hidden"),
                  *Array.new(@rows) { tag.span(class: "ds-skeleton", "aria-hidden": "true") } ])
    end
  end
end
