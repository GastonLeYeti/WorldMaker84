Rails.application.routes.draw do
  # The default Devise registration routes are skipped: they include
  # registrations#destroy (DELETE /users) and #cancel (GET /users/cancel), which
  # delete an account without anonymisation. Only sign-up and account edition
  # are routed; the account deletion has its own compliant action.
  devise_for :users, skip: :registrations
  devise_scope :user do
    resource :registration, only: %i[new create edit update], path: "users", path_names: { new: "sign_up" },
                            controller: "devise/registrations", as: :user_registration
  end

  # Components demonstration page: local environments only (absent in production).
  get "design-system", to: "design_system#show" if Rails.env.local?

  # Lookbook catalogue of the components: development only (the gem is in the
  # development group and Lookbook does not mount itself).
  mount Lookbook::Engine, at: "/lookbook" if Rails.env.development?

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Technical demonstration of the React island and of the cable channel:
  # never routed outside development and test.
  if Rails.env.development? || Rails.env.test?
    get "demo/island" => "demo/island#show", as: :demo_island
  end

  # Public landing for a visitor; a signed-in user is sent to the dashboard.
  root "home#show"

  # Dashboard of a signed-in user: target of the redirection after sign-in.
  get DashboardController::PATH => "dashboard#show", as: :dashboard

  # Profile of the signed-in account: singular, no account identifier in the path.
  # DELETE /profil is the only account deletion (anonymisation, see AccountDeletion).
  resource :profile, path: "profil", only: %i[show update destroy]

  # Screen « Rejoindre une partie »: code entry and invitations received.
  get JoinPartyScreen::SCREEN_PATH => "join_party_screens#show", as: :join_party_screen

  # Invitations received by the signed-in account (the invitee is not a member yet,
  # so these routes live outside /parties/:party_id).
  resources :invitations, only: :index, controller: "received_invitations", as: :received_invitations do
    member do
      post :accept
      post :decline
    end
  end
  # Planning page (React island) and its server read: sessions of every table of
  # the signed-in account (read only, JSON).
  get PlanningsController::PATH => "plannings#show", as: :planning
  get "planning/sessions" => "planning_sessions#index", as: :planning_sessions

  # Creation of a party: the GET screen saves nothing, its last step posts.
  resources :parties, only: %i[new create]

  # Existence check of a readable identifier (step « Joueurs » of the creation).
  get "/account_lookup", to: "account_lookups#show", as: :account_lookup

  # Joining a party with its shareable code: the code travels in the body of a
  # POST only, never in a path or a query string.
  post "/parties/join", to: "party_code_joins#create", as: :join_party_by_code

  # Tabs of a party: the page of a tab is declared in TabRegistry, its
  # controller inherits PartyShellController.
  scope "/parties/:party_id" do
    get "partie", to: "player_party_tabs#show", as: :player_party_tab
    get "ma-fiche", to: "my_sheets#show", as: :my_sheet_tab
    get "carte", to: "map_tabs#show", as: :map_tab

    # Guest list prepared at the creation, game master only.
    resource :prepared_invitees, only: %i[show destroy]

    # TV mode link, managed by the game master only.
    resource :tv_link, only: %i[show create destroy] do
      post :regenerate
      post :extend, action: :extend_lifetime
    end

    # Pitch of the party (free text of the game master), game master only.
    resource :pitch, only: %i[edit update], controller: "party_pitches", as: :party_pitch
    # Publication of the pitch to the players (final: no unpublishing route).
    post "pitch/publish", to: "party_pitch_publications#create", as: :publish_party_pitch

    # Nominative invitation by readable identifier, and its revocation while it
    # is pending, game master only.
    resources :invitations, only: %i[create destroy], controller: "party_invitations", as: :party_invitations

    # Shareable party code (generate/regenerate, read, revoke), game master only.
    resource :code, only: %i[show create destroy], controller: "party_codes", as: :party_code

    # Cancellation of a party still being generated, game master only.
    post "cancel", to: "party_cancellations#create", as: :cancel_party

    # Definitive deletion of a failed party, game master only.
    post "delete", to: "party_deletions#create", as: :delete_party

    # Definitive closing of the party, game master only.
    post "close", to: "party_closings#create", as: :close_party

    # Explicit publication of the map to the players, game master only.
    resources :token_positions, only: :update
    post "map/publish", to: "map_publications#create", as: :publish_party_map

    # Settings of the fog of war, game master only: memory on or off, manual
    # adjustment of the vision radius of a character.
    patch "map/fog_memory", to: "fog_memories#update", as: :party_fog_memory
    patch "characters/:id/vision_adjustment", to: "vision_adjustments#update", as: :character_vision_adjustment

    # Server-side computation of a sheet's characteristics, nothing saved.
    post "character_preview", to: "character_previews#create", as: :character_preview

    # Creation screen (steps race and job, nothing saved) and saved creation of
    # the signed-in player's sheet (players only).
    resources :characters, only: %i[new create]

    # Reading of the signed-in account's own sheet ("Ma fiche"), JSON.
    resource :character, only: :show

    # Principal map of the party, game master only: preview of a draw (nothing
    # saved) and saving of the kept draw or of an empty grid.
    post "map_preview", to: "party_map_previews#create", as: :party_map_preview
    post "map", to: "party_maps#create", as: :party_map
    patch "map", to: "map_edits#update"

    # Dice rolls of the table, any member: virtual roll (thrown by the server)
    # and entry of a physical roll. Both are saved, then broadcast.
    get "dice_rolls", to: "dice_rolls#index", as: :dice_rolls
    post "dice_rolls", to: "dice_rolls#create"
    post "physical_dice_rolls", to: "physical_dice_rolls#create", as: :physical_dice_rolls

    get "partie-mj", to: "gm_party_tabs#show", as: :gm_party_tab

    # Creature instances on the map and current hit points (damage, healing):
    # game master only.
    resources :creature_tokens, only: %i[create update destroy] do
      patch :hit_points, on: :member, to: "creature_token_hit_points#update"
    end
    patch "characters/:id/hit_points", to: "character_hit_points#update", as: :character_hit_points

    # Combat of the party: read by every member through the projection of his
    # role, run by the game master; a player checks the actions of his own
    # participant only.
    resource :combat, only: %i[show create destroy] do
      post :next_turn, to: "combat_turns#create"
      patch :order, to: "combat_orders#update"
      delete :placement, to: "combat_placements#destroy"
      # Options of the current participant, computed by the server (read only).
      get :reachable_cells, to: "combat_reachable_cells#show"
      get :weapons, to: "combat_weapons#show"
      get :targeting, to: "combat_targetings#show"
      get :area, to: "combat_areas#show"
      # Aim shown by the player to the game master (stored nowhere).
      post :aim, to: "combat_aims#create"
      resources :participants, only: %i[create update destroy], controller: "combat_participants"
    end

    # Sessions of the party (proposal, change, deletion: game master only) and
    # own attendance answer of the signed-in member.
    resources :game_sessions, only: %i[create update destroy] do
      resource :attendance, only: %i[show update], controller: "game_session_attendances"
    end
    # Next session to come and the answers of the table, any member, JSON.
    resource :next_session, only: :show
  end

  # Public answer link of a session e-mail, without account nor session: the
  # secret is the credential. GET shows a confirmation (mail scanners prefetch
  # links), POST records the answer.
  get "seances/reponse/:token", to: "attendance_links#show", as: :attendance_link
  post "seances/reponse/:token", to: "attendance_links#create"

  # Public TV screen: read only (GET), reached through the secret in the slug.
  get "tv/:slug", to: "tv_screens#show", as: :tv_screen
end
