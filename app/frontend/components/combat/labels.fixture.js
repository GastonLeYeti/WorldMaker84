// Labels of the combat components as config/locales/fr.yml serves them.
export const labels = {
  secret_badge: { label: "Secret", audience: "visible du MJ seulement" },
  initiative_order: {
    title: "Ordre d'initiative", round: "Round %{round}", current: "Tour en cours", initiative: "Initiative %{total}",
    tie: "Égalité", tie_hint: "Égalité parfaite : le MJ choisit l'ordre.", move_earlier: "Passer %{name} avant", move_later: "Passer %{name} après",
    hp: "PV %{current} sur %{max}", hp_value: "%{current} / %{max}", empty: "Aucun participant.",
    states: { wounded: "Blessé", critical: "Critique", down: "À terre" },
  },
  action_economy: { title: "Économie d'actions", action: "Action", bonus: "Action bonus", reaction: "Réaction", available: "Disponible", used: "Utilisée" },
  movement_meter: { title: "Déplacement", value: "%{remaining} / %{total} cases", exhausted: "Déplacement épuisé" },
  target_card: {
    targeted: "Ciblée", area: "Zone", distance: { one: "à %{count} case", other: "à %{count} cases" }, out_of_sight: "Hors de vue",
    defense: "Défense %{value}", hp: "PV %{current} / %{max}", selected: "Cible choisie",
  },
  action_picker: {
    title: "Actions", targeted: "Ciblée", area: "Zone", range: { one: "Portée %{count} case", other: "Portée %{count} cases" },
    formula: "Jet %{formula}", none_in_range: "Aucune cible à portée", empty: "Aucune action disponible.",
  },
  combat_mode: { mode: "Mode de jeu", exploration: "Exploration", combat: "Combat" },
  vision_radius: {
    title: "Rayon de vision", value: { one: "%{count} case", other: "%{count} cases" }, decrease: "Réduire le rayon de vision",
    increase: "Augmenter le rayon de vision", forced: "Forcé par le MJ", computed: { one: "Calculé : %{count} case", other: "Calculé : %{count} cases" },
    minimum: { one: "Minimum : %{count} case", other: "Minimum : %{count} cases" },
  },
  fog_legend: { title: "Brouillard", visible: "Visible", seen: "Déjà vu", never: "Jamais vu", game_master: "Le MJ voit toute la carte, sans brouillard." },
  map_editor: {
    title: "Outils de la carte", tools: "Outils de dessin", history: "Historique", terrain: "Terrain", wall: "Mur", city: "Ville",
    building: "Bâtiment", start: "Départ", eraser: "Gomme", undo: "Annuler", redo: "Rétablir",
  },
  map_zoom: { zoom: "Zoom de la carte", zoom_in: "Agrandir la carte", zoom_out: "Réduire la carte", zoom_level: "%{percent} %" },
  reconnect: { label: "Reconnexion…" },
}
