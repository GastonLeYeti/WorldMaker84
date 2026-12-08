# Live preview of the characteristics of a sheet. Nothing is saved: the values
# are computed on the server by Rules::CharacterSheet, so whatever the client
# displays is never the source of truth. The party comes from the PartyPolicy
# scope (404 outside the table, via PartyScoped); the race and the job are
# looked up in the universe of that party only, so a record of another
# universe, or of another kind, is a 404 like an unknown one. Any member of the
# table may ask. The answer is an explicit allowlist, never a serialized model.
class CharacterPreviewsController < ApplicationController
  include PartyScoped

  # POST /parties/:party_id/character_preview
  def create
    sheet = Rules::CharacterSheet.call(race: universe_record(Race, :race_id), job: universe_record(Job, :job_id),
                                       points: spread_points, bonus_skill: bonus_skill)
    render json: present(sheet)
  end

  private

  def universe_record(model, key)
    model.where(universe_id: party.universe_id).find(params[key])
  end

  # Optional skill of the global pool; an unknown id is a 404.
  def bonus_skill
    Skill.find(params[:bonus_skill_id]) if params[:bonus_skill_id].present?
  end

  # Only the six known characteristics are read, as non-negative integers
  # (anything else is ignored: the total is never taken from the request).
  def spread_points
    raw = params[:points]
    return {} unless raw.respond_to?(:permit)

    Rules::CharacterSheet::CHARACTERISTICS.each_with_object({}) do |key, points|
      value = raw[key]
      points[key] = value.to_i.clamp(0, MAX_POINTS) if value.is_a?(Integer) || value.to_s.match?(/\A\d+\z/)
    end
  end

  # Technical guard against absurd values; the rule (6 points) is validated at
  # sheet creation, not by this preview.
  MAX_POINTS = 1_000

  def present(sheet)
    { characteristics: sheet.characteristics.transform_values { |c| c.slice(:base, :race, :job, :points, :total, :modifier) },
      skills: sheet.skills.map { |skill| { name: skill[:name], origin: skill[:origin] } } }
  end
end
