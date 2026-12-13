# Badge of the skill pool: common to every universe, frozen in V1, so shown
# read-only. Only the usage in the current party is ever displayed next to it
# (decision 24), never a platform-wide count.
class ReadOnlyPoolBadgeComponent < ViewComponent::Base
  def call
    render(ChipComponent.new) do
      safe_join([ render(IconComponent.new(name: :lock)), " ", t("library_sheet.pool.badge") ])
    end
  end
end
