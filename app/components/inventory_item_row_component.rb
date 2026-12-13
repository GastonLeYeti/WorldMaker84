# Row of an object of a sheet: equipped or in the bag, nothing else (no slots,
# no weight, no level: decision 22). The restriction is written by a
# RestrictionBadge. « Équiper » is replaced by the reason when the server says
# the restriction forbids it (+blocked_reason+); the component never decides
# who may equip. Meant for a <ul class="ds-list">.
class InventoryItemRowComponent < ViewComponent::Base
  renders_one :restriction

  # +toggle_url+: where the equip / unequip form posts (PATCH), nil to show the
  # row without control (the game master reading a sheet).
  def initialize(name:, equipped:, detail: nil, toggle_url: nil, blocked_reason: nil)
    @name = name
    @equipped = equipped
    @detail = detail
    @toggle_url = toggle_url
    @blocked_reason = blocked_reason
    super()
  end

  def call
    tag.li(class: class_names("ds-list-row", "ds-inventory-item", "ds-inventory-item--equipped": @equipped)) do
      safe_join([ summary, tag.div(trailing, class: "ds-inventory-item__side") ])
    end
  end

  private

  def summary
    tag.div(class: "ds-inventory-item__summary") do
      safe_join([ tag.div(@name, class: "ds-list-row__title"),
                  (tag.div(@detail, class: "ds-list-row__detail ds-tabular") if @detail),
                  (restriction if restriction?) ].compact)
    end
  end

  def trailing
    safe_join([ render(StatusBadgeComponent.new(tone: @equipped ? :accent : :neutral)) { state_text }, control ].compact)
  end

  def state_text = t(@equipped ? "library_sheet.inventory.equipped" : "library_sheet.inventory.in_bag")

  def control
    return tag.span(t("library_sheet.inventory.blocked", reason: @blocked_reason), class: "ds-inventory-item__blocked") if @blocked_reason && !@equipped
    return unless @toggle_url

    key = @equipped ? "unequip" : "equip"
    button_to(t("library_sheet.inventory.#{key}"), @toggle_url, method: :patch, class: "ds-button ds-button--secondary",
              form_class: "ds-inventory-item__form", "aria-label": t("library_sheet.inventory.#{key}_named", name: @name))
  end
end
