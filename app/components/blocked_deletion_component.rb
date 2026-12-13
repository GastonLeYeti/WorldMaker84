# Deletion of a referential entry (race, job, weapon, creature). When sheets of
# the current party use the entry, the button is off (dashed, never opacity
# alone) and the reason is written next to it; the count is the usage in this
# party only, never a platform total (decision 24). The server enforces the
# block too; this only tells it.
class BlockedDeletionComponent < ViewComponent::Base
  # +usage_count+: sheets of the current party that use the entry.
  # +delete_url+: DELETE target, used when nothing blocks.
  def initialize(name:, usage_count:, delete_url:, scope: nil)
    @name = name
    @usage_count = usage_count.to_i
    @delete_url = delete_url
    @reason_id = [ "deletion-reason", scope, name.parameterize ].compact.join("-")
    super()
  end

  def blocked? = @usage_count.positive?

  def call
    tag.div(class: class_names("ds-blocked-deletion", "ds-blocked-deletion--blocked": blocked?)) do
      safe_join([ control, tag.p(reason, id: @reason_id, class: "ds-blocked-deletion__reason") ])
    end
  end

  private

  def reason
    blocked? ? t("library_sheet.blocked_deletion.reason", count: @usage_count) : t("library_sheet.blocked_deletion.free")
  end

  def label = t("library_sheet.blocked_deletion.delete")

  def control
    named = t("library_sheet.blocked_deletion.delete_named", name: @name)
    return tag.button(label, type: "button", disabled: true, class: "ds-button ds-button--danger", "aria-label": named, "aria-describedby": @reason_id) if blocked?

    button_to(label, @delete_url, method: :delete, class: "ds-button ds-button--danger", form_class: "ds-blocked-deletion__form",
              "aria-label": named, "aria-describedby": @reason_id)
  end
end
