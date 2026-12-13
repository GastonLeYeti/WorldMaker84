# Lookbook catalogue of the presence stack of the party bar, the progress of a
# generation and the dashboard "À faire" panel. Every preview shows all the
# states of a component in both themes (the templates of tv_presence/ repeat
# their body once per colour scheme). Sample data only: nothing is wired to a
# screen nor sent to a server.
class TvPresenceComponentsPreview < ViewComponent::Preview
  # @label Présence (pile de pions, « TV connectée » côté MJ)
  def presence_stack
    render_with_template(template: "tv_presence/presence_stack", locals: { players: players })
  end

  # @label Génération (en cours, terminé, échec, états communs)
  def generation_progress
    render_with_template(template: "tv_presence/generation_progress", locals: { batch: GenerationProgressComponent::Batch })
  end

  # @label Tableau de bord : À faire
  def dashboard_todo
    render_with_template(template: "tv_presence/dashboard_todo", locals: { task: DashboardTodoComponent::Task })
  end

  private

  def players
    player = PresenceStackComponent::Player
    [ player.new(name: "Maëlle", online: true), player.new(name: "Oren", online: true),
      player.new(name: "Selka", online: false), player.new(name: "Brann", online: false) ]
  end
end
