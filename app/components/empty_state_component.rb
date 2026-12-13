# Empty state of a list: one sentence and the next action, on a plane. The
# action is a slot (a button or a link of the screen), never a built-in
# control: the screen decides what comes next.
class EmptyStateComponent < ViewComponent::Base
  renders_one :action

  def initialize(title:, hint: nil)
    @title = title
    @hint = hint
    super()
  end

  def call
    tag.div(class: "ds-state ds-state--empty ds-card") do
      safe_join([ tag.p(@title, class: "ds-state__title"),
                  (tag.p(@hint, class: "ds-state__hint") if @hint),
                  (tag.div(action, class: "ds-state__action") if action?) ].compact)
    end
  end
end
