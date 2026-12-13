# Lookbook catalogue of the sheet, inventory and "Préparer" components of the
# component library. Every preview shows all the states of a component in both
# themes (the templates of library_sheet/ repeat their body once per colour
# scheme). Sample data only: nothing is saved nor wired to a screen.
class LibrarySheetPreview < ViewComponent::Preview
  # @label Tuile de caractéristique en lecture seule
  def characteristic_tile
    render_with_template(template: "library_sheet/characteristic_tile")
  end

  # @label Ligne de compétence
  def skill_row
    render_with_template(template: "library_sheet/skill_row")
  end

  # @label Fiche vitale (PV, défense, initiative, états)
  def vitals_card
    render_with_template(template: "library_sheet/vitals_card", locals: { summaries: sample_summaries })
  end

  # @label Barre de progression (PV)
  def progress_bar
    render_with_template(template: "library_sheet/progress_bar")
  end

  # @label Tuile de chiffre
  def stat_tile
    render_with_template(template: "library_sheet/stat_tile")
  end

  # @label Badge de restriction
  def restriction_badge
    render_with_template(template: "library_sheet/restriction_badge")
  end

  # @label Ligne d'objet (équipé, sac, restreint)
  def inventory_item_row
    render_with_template(template: "library_sheet/inventory_item_row")
  end

  # @label Statut du porteur
  def bearer_status
    render_with_template(template: "library_sheet/bearer_status")
  end

  # @label Fiches : bascule liste / carrousel
  def sheet_browser
    render_with_template(template: "library_sheet/sheet_browser", locals: { summaries: sample_summaries })
  end

  # @label Liste compacte des fiches
  def sheet_list
    render_with_template(template: "library_sheet/sheet_list", locals: { summaries: sample_summaries })
  end

  # @label Carrousel des fiches
  def sheet_carousel
    render_with_template(template: "library_sheet/sheet_carousel", locals: { summaries: sample_summaries })
  end

  # @label Tableau de référentiel (liste, éditeur, vide, chargement, erreur)
  def referential_table
    render_with_template(template: "library_sheet/referential_table", locals: { rows: sample_rows })
  end

  # @label Suppression bloquée
  def blocked_deletion
    render_with_template(template: "library_sheet/blocked_deletion")
  end

  # @label Badge du pool en lecture seule
  def read_only_pool_badge
    render_with_template(template: "library_sheet/read_only_pool_badge")
  end

  # @label Éditeur de modificateurs
  def modifier_editor
    render_with_template(template: "library_sheet/modifier_editor")
  end

  # @label Groupe de doublons
  def duplicate_group
    render_with_template(template: "library_sheet/duplicate_group")
  end

  # @label Carte de créature
  def creature_card
    render_with_template(template: "library_sheet/creature_card")
  end

  # @label PNJ rencontrés
  def npc_met_list
    render_with_template(template: "library_sheet/npc_met_list")
  end

  # @label Lecteur de la bible
  def bible_reader
    render_with_template(template: "library_sheet/bible_reader")
  end

  # @label États vide, chargement et erreur
  def states
    render_with_template(template: "library_sheet/states")
  end

  private

  def sample_summaries
    summary = VitalsCardComponent::Summary
    [ summary.new(name: "Nora", subtitle: "Elfe · Rôdeur", hp: 18, hp_max: 20, defense: 14, initiative: 3),
      summary.new(name: "Ilan", subtitle: "Nain · Forgeron", hp: 9, hp_max: 20, hp_state: :wounded, defense: 16, initiative: -1),
      summary.new(name: "Mira", subtitle: "Humaine · Barde", hp: 4, hp_max: 16, hp_state: :critical, defense: 12, initiative: 1),
      summary.new(name: "Teo", subtitle: "Gnome · Voleur", hp: 0, hp_max: 14, hp_state: :down, defense: 13, initiative: 2) ]
  end

  def sample_rows
    row = ReferentialTableComponent::Row
    [ row.new(name: "Elfe", modifiers: [ [ "Dextérité", 2 ], [ "Force", -1 ] ], own_skill: "Vision nocturne", usage: 3, selected: true, edit_url: "#"),
      row.new(name: "Nain", modifiers: [ [ "Constitution", 2 ] ], own_skill: "Résistance", usage: 0, edit_url: "#"),
      row.new(name: "Humain", modifiers: [], own_skill: "Polyvalence", usage: 1, edit_url: "#") ]
  end
end
