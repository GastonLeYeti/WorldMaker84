# Stepper of the sheet creation: a named navigation listing the four steps,
# the current one announced with aria-current="step". A step already reachable
# is a link (the choices travel in the query); a step not delivered yet is
# plain text, never a dead link.
class CreationStepperComponent < ViewComponent::Base
  STEPS = %i[race job characteristics bonus_skill].freeze

  Step = Data.define(:number, :label, :state, :href)

  # +links+: { step number => href } of the reachable steps.
  def initialize(current:, links:)
    @current = current
    @links = links
    super()
  end

  def steps
    STEPS.each_with_index.map do |key, index|
      number = index + 1
      Step.new(number: number, label: t("character_creation.steps.#{key}"), state: state_of(number), href: @links[number])
    end
  end

  # Pill (number, or a check once done; decorative) and label of a step.
  def step_content(step)
    pill = tag.span(step.state == :done ? render(IconComponent.new(name: :check)) : step.number,
                    class: class_names("creation-stepper__pill", "creation-stepper__pill--#{step.state}"), "aria-hidden": "true")
    safe_join([ pill, tag.span(step.label, class: "creation-stepper__label") ])
  end

  private

  def state_of(number)
    return :current if number == @current

    number < @current ? :done : :upcoming
  end
end
