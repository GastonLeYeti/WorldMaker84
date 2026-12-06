# Stepper of a creation flow (sheet or party): a named navigation listing the
# steps, the current one announced with aria-current="step". A step already
# reachable is a link (the choices travel in the query); a step not delivered
# yet is plain text, never a dead link.
class CreationStepperComponent < ViewComponent::Base
  # Steps and locale scope of each flow.
  FLOWS = {
    sheet: { steps: %i[race job characteristics bonus_skill], scope: "character_creation" },
    party: { steps: %i[universe players calibration], scope: "party_creation" }
  }.freeze
  STEPS = FLOWS.dig(:sheet, :steps)

  Step = Data.define(:number, :label, :state, :href)

  # +links+: { step number => href } of the reachable steps.
  def initialize(current:, links:, flow: :sheet)
    @current = current
    @links = links
    @flow = FLOWS.fetch(flow)
    super()
  end

  def steps
    @flow[:steps].each_with_index.map do |key, index|
      number = index + 1
      Step.new(number: number, label: t("#{scope}.steps.#{key}"), state: state_of(number), href: @links[number])
    end
  end

  def label
    t("#{scope}.stepper_label")
  end

  # Pill (number, or a check once done; decorative) and label of a step.
  def step_content(step)
    pill = tag.span(step.state == :done ? render(IconComponent.new(name: :check)) : step.number,
                    class: class_names("creation-stepper__pill", "creation-stepper__pill--#{step.state}"), "aria-hidden": "true")
    safe_join([ pill, tag.span(step.label, class: "creation-stepper__label") ])
  end

  private

  def scope = @flow[:scope]

  def state_of(number)
    return :current if number == @current

    number < @current ? :done : :upcoming
  end
end
