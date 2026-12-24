# Helpers for the acceptance specs of the creation of a party (name, starting
# universe, size, X per section, pitch, status "generating" at once).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - action: `POST /parties` (`resources :parties, only: %i[new create]`),
#   HTTP only, CSRF protected, authorized with `PartyPolicy#create?`; a
#   visitor is redirected to the sign-in page. Success: a redirect (target
#   free). Refusal for a validation reason: 422 (`unprocessable_content`).
# - parameters, under `party`: `name` (required), `universe_id` (the id of an
#   official universe, or "blank" (`PartiesController::BLANK`) for the blank
#   universe), `size` ("small", "medium" or "large"), `weapons_count` and
#   `creatures_count` (a non-negative integer, or "all"; 50 when absent),
#   `pitch` (optional, empty accepted). No other parameter is read: the
#   status is never taken from the request.
# - the universe is resolved through `policy_scope(Universe)`: a universe of
#   another account, or an unknown id, gives the same 404 and nothing is
#   written. An official universe is never attached: the party gets a copy
#   owned by the game master (OfficialUniverseCopier), made before the
#   generation is enqueued. "blank" attaches a new universe of the game master
#   with no content. A universe already attached to a party is never reused
#   (docs/parties-et-generation.md, « Chaque univers est unique à une partie »).
# - stored values, read through the model whatever their representation:
#   `Party#size` ("small" | "medium" | "large"), `Party#npc_count` (10 | 30 |
#   50), `Party#weapons_draw` and `Party#creatures_draw` (an Integer >= 0, or
#   the Symbol `:all`).
# - effects: one Party "generating", one PartyMembership of the creator with
#   the game master role, then `PartyGeneration.launch(party)` (exactly one
#   PartyGenerationJob enqueued); the generation itself never runs in the
#   request.
module PartyCreationHelpers
  def creation_path = "/parties"

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Valid parameters of a creation on +universe_id+, merged with +overrides+.
  def creation_params(universe_id:, **overrides)
    { name: "Les Brumes d'Ys", universe_id: universe_id.to_s, size: "medium", pitch: "" }.merge(overrides)
  end

  # Posts the creation as the signed-in account, with a valid CSRF token.
  def create_party(party_params)
    token = page_csrf_token
    post creation_path, params: { party: party_params }, headers: { "X-CSRF-Token" => token }
  end

  # Row counts of every table a creation may write.
  def creation_row_counts
    [ Party, PartyMembership, Universe, Race, Job, Armory ].to_h { |model| [ model.name, model.count ] }
  end

  def enqueued_generation_jobs
    ActiveJob::Base.queue_adapter.enqueued_jobs.select { |job| job[:job] == PartyGenerationJob }
  end

  def official_universe_with_content
    create(:universe, :official, name: "Terres d'Ambre").tap do |universe|
      create(:race, universe: universe, name: "Elfe")
      create(:race, universe: universe, name: "Nain")
      create(:job, universe: universe, name: "Rôdeur")
    end
  end

  def gm_role_key = PartyMembership.roles.keys.find { |key| key.match?(/\A(gm|mj|game_master)\z/) }

  def generating_key = Party.statuses.keys.find { |key| key.match?(/\A(generating|en_generation)\z/) }
end
