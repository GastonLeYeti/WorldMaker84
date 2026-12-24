# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_24_101000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "armories", force: :cascade do |t|
    t.bigint "universe_id", null: false
    t.bigint "source_universe_id"
    t.string "name", null: false
    t.string "range_type"
    t.boolean "all_races", default: true, null: false
    t.boolean "all_jobs", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "kind"
    t.string "damage"
    t.integer "range"
    t.string "rarity"
    t.string "category", default: "weapon", null: false
    t.integer "armor_value", default: 0, null: false
    t.string "area_shape"
    t.integer "area_size"
    t.index ["source_universe_id"], name: "index_armories_on_source_universe_id"
    t.index ["universe_id"], name: "index_armories_on_universe_id"
    t.check_constraint "(kind IS NULL OR kind::text = 'power'::text OR kind::text = 'melee'::text AND range_type IS NULL OR kind::text = 'explosive'::text AND range_type::text = 'area'::text OR (kind::text = ANY (ARRAY['ranged'::character varying, 'thrown'::character varying]::text[])) AND range_type IS NOT NULL) AND NOT (kind IS NULL AND range_type IS NULL)", name: "armories_kind_range_type_consistent"
    t.check_constraint "\nCASE\n    WHEN NOT range_type::text IS DISTINCT FROM 'area'::text THEN area_shape IS NOT NULL AND area_size IS NOT NULL AND (area_shape::text = 'cell'::text AND area_size = 0 OR (area_shape::text = ANY (ARRAY['cross'::character varying, 'circle'::character varying]::text[])) AND (area_size = ANY (ARRAY[1, 2, 3])) OR area_shape::text = 'line'::text AND (area_size = ANY (ARRAY[3, 5, 7])) OR area_shape::text = 'cone'::text AND (area_size = ANY (ARRAY[2, 3, 4])))\n    ELSE area_shape IS NULL AND area_size IS NULL\nEND", name: "armories_area_shape_consistent"
    t.check_constraint "armor_value >= 0", name: "armories_armor_value_not_negative"
    t.check_constraint "btrim(name::text) <> ''::text", name: "armories_name_not_blank"
    t.check_constraint "category::text <> 'weapon'::text OR armor_value = 0", name: "armories_weapon_without_armor"
    t.check_constraint "category::text = ANY (ARRAY['weapon'::character varying, 'armor'::character varying]::text[])", name: "armories_category_known"
    t.check_constraint "damage IS NULL OR damage::text ~ '^[1-9][0-9]*d[1-9][0-9]*(\\+[0-9]+)?$'::text", name: "armories_damage_format"
    t.check_constraint "kind IS NULL OR (kind::text = ANY (ARRAY['melee'::character varying, 'ranged'::character varying, 'thrown'::character varying, 'explosive'::character varying, 'power'::character varying]::text[]))", name: "armories_kind_known"
    t.check_constraint "range IS NULL OR range >= 1", name: "armories_range_positive"
    t.check_constraint "range_type IS NULL OR (range_type::text = ANY (ARRAY['targeted'::character varying, 'area'::character varying]::text[]))", name: "armories_range_type_known"
    t.check_constraint "rarity IS NULL OR (rarity::text = ANY (ARRAY['common'::character varying, 'uncommon'::character varying, 'rare'::character varying, 'epic'::character varying, 'legendary'::character varying]::text[]))", name: "armories_rarity_known"
  end

  create_table "armory_jobs", force: :cascade do |t|
    t.bigint "armory_id", null: false
    t.bigint "job_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["armory_id", "job_id"], name: "index_armory_jobs_on_armory_id_and_job_id", unique: true
    t.index ["armory_id"], name: "index_armory_jobs_on_armory_id"
    t.index ["job_id"], name: "index_armory_jobs_on_job_id"
  end

  create_table "armory_races", force: :cascade do |t|
    t.bigint "armory_id", null: false
    t.bigint "race_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["armory_id", "race_id"], name: "index_armory_races_on_armory_id_and_race_id", unique: true
    t.index ["armory_id"], name: "index_armory_races_on_armory_id"
    t.index ["race_id"], name: "index_armory_races_on_race_id"
  end

  create_table "channel_presences", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.bigint "user_id"
    t.string "kind", null: false
    t.string "connection_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["connection_key"], name: "index_channel_presences_on_connection_key", unique: true
    t.index ["expires_at"], name: "index_channel_presences_on_expires_at"
    t.index ["party_id", "kind", "user_id"], name: "index_channel_presences_on_party_id_and_kind_and_user_id"
    t.index ["party_id"], name: "index_channel_presences_on_party_id"
    t.index ["user_id"], name: "index_channel_presences_on_user_id"
    t.check_constraint "(kind::text = 'party'::text) = (user_id IS NOT NULL)", name: "channel_presences_user_for_party_only"
    t.check_constraint "kind::text = ANY (ARRAY['party'::character varying, 'tv'::character varying]::text[])", name: "channel_presences_kind_known"
  end

  create_table "characters", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.bigint "user_id", null: false
    t.bigint "race_id", null: false
    t.bigint "job_id", null: false
    t.bigint "bonus_skill_id", null: false
    t.integer "strength_points", default: 0, null: false
    t.integer "dexterity_points", default: 0, null: false
    t.integer "constitution_points", default: 0, null: false
    t.integer "intelligence_points", default: 0, null: false
    t.integer "wisdom_points", default: 0, null: false
    t.integer "charisma_points", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name", null: false
    t.integer "current_hit_points"
    t.integer "vision_adjustment", default: 0, null: false
    t.index ["bonus_skill_id"], name: "index_characters_on_bonus_skill_id"
    t.index ["job_id"], name: "index_characters_on_job_id"
    t.index ["party_id", "user_id"], name: "index_characters_on_party_id_and_user_id", unique: true
    t.index ["party_id"], name: "index_characters_on_party_id"
    t.index ["race_id"], name: "index_characters_on_race_id"
    t.index ["user_id"], name: "index_characters_on_user_id"
    t.check_constraint "(strength_points + dexterity_points + constitution_points + intelligence_points + wisdom_points + charisma_points) = 6", name: "characters_points_total_six"
    t.check_constraint "charisma_points >= 0", name: "characters_charisma_points_not_negative"
    t.check_constraint "constitution_points >= 0", name: "characters_constitution_points_not_negative"
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 30", name: "characters_name_length"
    t.check_constraint "current_hit_points >= 0", name: "characters_current_hit_points_not_negative"
    t.check_constraint "dexterity_points >= 0", name: "characters_dexterity_points_not_negative"
    t.check_constraint "intelligence_points >= 0", name: "characters_intelligence_points_not_negative"
    t.check_constraint "strength_points >= 0", name: "characters_strength_points_not_negative"
    t.check_constraint "wisdom_points >= 0", name: "characters_wisdom_points_not_negative"
    t.check_constraint "vision_adjustment >= -10 AND vision_adjustment <= 10", name: "characters_vision_adjustment_range"
  end

  create_table "combat_participants", force: :cascade do |t|
    t.bigint "combat_id", null: false
    t.bigint "character_id"
    t.bigint "creature_token_id"
    t.integer "position", null: false
    t.integer "initiative", null: false
    t.integer "dexterity", null: false
    t.boolean "action_used", default: false, null: false
    t.boolean "bonus_action_used", default: false, null: false
    t.boolean "reaction_used", default: false, null: false
    t.integer "movement_used", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "start_x"
    t.integer "start_y"
    t.index ["character_id"], name: "index_combat_participants_on_character_id"
    t.index ["combat_id", "character_id"], name: "index_combat_participants_on_combat_id_and_character_id", unique: true, where: "(character_id IS NOT NULL)"
    t.index ["combat_id", "creature_token_id"], name: "index_combat_participants_on_combat_id_and_creature_token_id", unique: true, where: "(creature_token_id IS NOT NULL)"
    t.index ["combat_id"], name: "index_combat_participants_on_combat_id"
    t.index ["creature_token_id"], name: "index_combat_participants_on_creature_token_id"
    t.check_constraint "(start_x IS NULL) = (start_y IS NULL)", name: "combat_participants_start_cell_complete"
    t.check_constraint "movement_used >= 0", name: "combat_participants_movement_not_negative"
    t.check_constraint "num_nonnulls(character_id, creature_token_id) = 1", name: "combat_participants_one_fighter"
  end

  create_table "combats", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.integer "round", default: 1, null: false
    t.bigint "current_participant_id"
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "placement", default: false, null: false
    t.index ["party_id"], name: "index_combats_on_party_id"
    t.index ["party_id"], name: "index_combats_one_active_per_party", unique: true, where: "(ended_at IS NULL)"
    t.check_constraint "NOT placement OR current_participant_id IS NULL", name: "combats_placement_without_current_participant"
    t.check_constraint "round >= 1", name: "combats_round_positive"
  end

  create_table "creature_tokens", force: :cascade do |t|
    t.bigint "map_state_id", null: false
    t.bigint "creature_id", null: false
    t.integer "x", null: false
    t.integer "y", null: false
    t.integer "number", null: false
    t.integer "current_hit_points", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creature_id"], name: "index_creature_tokens_on_creature_id"
    t.index ["map_state_id", "creature_id", "number"], name: "index_creature_tokens_on_map_creature_number", unique: true
    t.index ["map_state_id", "x", "y"], name: "index_creature_tokens_on_map_state_id_and_x_and_y", unique: true
    t.index ["map_state_id"], name: "index_creature_tokens_on_map_state_id"
    t.check_constraint "current_hit_points >= 0", name: "creature_tokens_current_hit_points_not_negative"
    t.check_constraint "number >= 1", name: "creature_tokens_number_positive"
    t.check_constraint "x >= 0 AND y >= 0", name: "creature_tokens_coordinates_not_negative"
  end

  create_table "creatures", force: :cascade do |t|
    t.bigint "universe_id", null: false
    t.bigint "source_universe_id"
    t.string "name", null: false
    t.text "description"
    t.integer "strength", null: false
    t.integer "dexterity", null: false
    t.integer "constitution", null: false
    t.integer "intelligence", null: false
    t.integer "wisdom", null: false
    t.integer "charisma", null: false
    t.integer "hit_points", null: false
    t.string "behavior", limit: 280
    t.string "rarity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_universe_id"], name: "index_creatures_on_source_universe_id"
    t.index ["universe_id", "name"], name: "index_creatures_on_universe_id_and_name", unique: true
    t.index ["universe_id"], name: "index_creatures_on_universe_id"
    t.check_constraint "btrim(name::text) <> ''::text", name: "creatures_name_not_blank"
    t.check_constraint "charisma >= 1 AND charisma <= 30", name: "creatures_charisma_range"
    t.check_constraint "constitution >= 1 AND constitution <= 30", name: "creatures_constitution_range"
    t.check_constraint "dexterity >= 1 AND dexterity <= 30", name: "creatures_dexterity_range"
    t.check_constraint "hit_points >= 1 AND hit_points <= 999", name: "creatures_hit_points_range"
    t.check_constraint "intelligence >= 1 AND intelligence <= 30", name: "creatures_intelligence_range"
    t.check_constraint "rarity::text = ANY (ARRAY['common'::character varying, 'uncommon'::character varying, 'rare'::character varying, 'epic'::character varying, 'legendary'::character varying]::text[])", name: "creatures_rarity_known"
    t.check_constraint "strength >= 1 AND strength <= 30", name: "creatures_strength_range"
    t.check_constraint "wisdom >= 1 AND wisdom <= 30", name: "creatures_wisdom_range"
  end

  create_table "dice_rolls", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.bigint "user_id", null: false
    t.string "mode", null: false
    t.jsonb "composition", null: false
    t.integer "modifier", default: 0, null: false
    t.string "advantage", default: "none", null: false
    t.integer "advantage_sides"
    t.jsonb "dice", null: false
    t.integer "total", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id", "created_at", "id"], name: "index_dice_rolls_on_party_and_chronology"
    t.index ["party_id"], name: "index_dice_rolls_on_party_id"
    t.index ["user_id"], name: "index_dice_rolls_on_user_id"
    t.check_constraint "advantage::text = ANY (ARRAY['none'::character varying, 'advantage'::character varying, 'disadvantage'::character varying]::text[])", name: "dice_rolls_advantage_known"
    t.check_constraint "jsonb_typeof(composition) = 'array'::text AND jsonb_typeof(dice) = 'array'::text", name: "dice_rolls_json_arrays"
    t.check_constraint "mode::text = ANY (ARRAY['virtual'::character varying, 'physical'::character varying]::text[])", name: "dice_rolls_mode_known"
  end

  create_table "game_session_attendances", force: :cascade do |t|
    t.bigint "game_session_id", null: false
    t.bigint "party_membership_id", null: false
    t.string "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_session_id", "party_membership_id"], name: "index_game_session_attendances_one_per_member", unique: true
    t.index ["party_membership_id"], name: "index_game_session_attendances_on_party_membership_id"
    t.check_constraint "status::text = ANY (ARRAY['present'::character varying::text, 'maybe'::character varying::text, 'absent'::character varying::text])", name: "game_session_attendances_status_known"
  end

  create_table "game_session_response_tokens", force: :cascade do |t|
    t.bigint "game_session_id", null: false
    t.bigint "party_membership_id", null: false
    t.string "token_digest", null: false
    t.string "status", null: false
    t.datetime "expires_at", null: false
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_session_id"], name: "index_game_session_response_tokens_on_game_session_id"
    t.index ["party_membership_id"], name: "index_game_session_response_tokens_on_party_membership_id"
    t.index ["token_digest"], name: "index_game_session_response_tokens_on_token_digest", unique: true
    t.check_constraint "status::text = ANY (ARRAY['present'::character varying::text, 'absent'::character varying::text])", name: "game_session_response_tokens_status_link_only"
  end

  create_table "game_sessions", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.bigint "author_id", null: false
    t.datetime "starts_at", null: false
    t.integer "duration_minutes", null: false
    t.string "location", null: false
    t.text "location_details"
    t.text "message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "follow_up_enabled", default: true, null: false
    t.index ["author_id"], name: "index_game_sessions_on_author_id"
    t.index ["party_id"], name: "index_game_sessions_on_party_id"
    t.index ["starts_at"], name: "index_game_sessions_on_starts_at"
    t.check_constraint "(location::text = 'other'::text) = (location_details IS NOT NULL AND btrim(location_details) <> ''::text)", name: "game_sessions_location_details_only_for_other"
    t.check_constraint "duration_minutes > 0", name: "game_sessions_duration_positive"
    t.check_constraint "location::text = ANY (ARRAY['online'::character varying::text, 'at_gm_home'::character varying::text, 'other'::character varying::text])", name: "game_sessions_location_known"
  end

  create_table "jobs", force: :cascade do |t|
    t.bigint "universe_id", null: false
    t.bigint "source_universe_id"
    t.string "name", null: false
    t.text "own_skill", null: false
    t.integer "strength_modifier", default: 0, null: false
    t.integer "dexterity_modifier", default: 0, null: false
    t.integer "constitution_modifier", default: 0, null: false
    t.integer "intelligence_modifier", default: 0, null: false
    t.integer "wisdom_modifier", default: 0, null: false
    t.integer "charisma_modifier", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "hit_die", null: false
    t.index ["source_universe_id"], name: "index_jobs_on_source_universe_id"
    t.index ["universe_id"], name: "index_jobs_on_universe_id"
    t.check_constraint "btrim(name::text) <> ''::text", name: "jobs_name_not_blank"
    t.check_constraint "btrim(own_skill) <> ''::text", name: "jobs_own_skill_not_blank"
    t.check_constraint "hit_die::text = ANY (ARRAY['d6'::character varying, 'd8'::character varying, 'd10'::character varying, 'd12'::character varying]::text[])", name: "jobs_hit_die_allowed"
  end

  create_table "map_states", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.integer "width", null: false
    t.integer "height", null: false
    t.jsonb "cells", default: [], null: false
    t.jsonb "start_points", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "published_at"
    t.binary "seen_cells", default: "", null: false
    t.boolean "fog_memory", default: true, null: false
    t.index ["party_id"], name: "index_map_states_on_party_id", unique: true
    t.check_constraint "jsonb_typeof(cells) = 'array'::text AND jsonb_typeof(start_points) = 'array'::text", name: "map_states_json_arrays"
    t.check_constraint "width >= 1 AND height >= 1", name: "map_states_dimensions_positive"
  end

  create_table "notification_preferences", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "category", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "category"], name: "index_notification_preferences_on_user_id_and_category", unique: true
    t.check_constraint "category::text = ANY (ARRAY['sessions'::character varying::text, 'reminder_24h'::character varying::text, 'player_response'::character varying::text, 'invitation'::character varying::text, 'follow_up'::character varying::text])", name: "notification_preferences_category_known"
  end

  create_table "parties", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "status", default: "generating", null: false
    t.datetime "closed_at"
    t.text "pitch"
    t.bigint "universe_id"
    t.text "published_pitch"
    t.datetime "pitch_published_at"
    t.string "size", default: "medium", null: false
    t.integer "weapons_count", default: 50
    t.integer "creatures_count", default: 50
    t.string "creation_key"
    t.index ["creation_key"], name: "index_parties_on_creation_key", unique: true
    t.index ["universe_id"], name: "index_parties_on_universe_id"
    t.check_constraint "creatures_count IS NULL OR creatures_count >= 0", name: "parties_creatures_count_not_negative"
    t.check_constraint "char_length(name::text) <= 80", name: "parties_name_max_length"
    t.check_constraint "(published_pitch IS NULL) = (pitch_published_at IS NULL)", name: "parties_published_pitch_with_date"
    t.check_constraint "char_length(pitch) <= 20000", name: "parties_pitch_max_length"
    t.check_constraint "char_length(published_pitch) <= 20000", name: "parties_published_pitch_max_length"
    t.check_constraint "size::text = ANY (ARRAY['small'::character varying, 'medium'::character varying, 'large'::character varying]::text[])", name: "parties_size_known"
    t.check_constraint "closed_at IS NULL OR status::text = 'ready'::text", name: "parties_closed_only_when_ready"
    t.check_constraint "status::text = ANY (ARRAY['generating'::character varying::text, 'ready'::character varying::text, 'failed'::character varying::text])", name: "parties_status_known"
    t.check_constraint "weapons_count IS NULL OR weapons_count >= 0", name: "parties_weapons_count_not_negative"
  end

  create_table "party_invitations", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.bigint "creator_id", null: false
    t.bigint "invited_user_id"
    t.integer "kind", null: false
    t.integer "state", default: 0, null: false
    t.string "code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_party_invitations_on_code", unique: true
    t.index ["creator_id"], name: "index_party_invitations_on_creator_id"
    t.index ["invited_user_id"], name: "index_party_invitations_on_invited_user_id"
    t.index ["party_id", "invited_user_id"], name: "index_party_invitations_one_pending_nominative", unique: true, where: "((kind = 0) AND (state = 0))"
    t.index ["party_id"], name: "index_party_invitations_on_party_id"
    t.index ["party_id"], name: "index_party_invitations_one_active_code", unique: true, where: "((kind = 1) AND (state = 0))"
    t.check_constraint "kind = 0 AND invited_user_id IS NOT NULL AND code IS NULL OR kind = 1 AND invited_user_id IS NULL AND code IS NOT NULL", name: "party_invitations_kind_matches_columns"
    t.check_constraint "kind = ANY (ARRAY[0, 1])", name: "party_invitations_kind_known"
    t.check_constraint "state = ANY (ARRAY[0, 1, 2, 3])", name: "party_invitations_state_known"
  end

  create_table "party_memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "party_id", null: false
    t.integer "role", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id", "user_id"], name: "index_party_memberships_on_party_id_and_user_id", unique: true
    t.index ["party_id"], name: "index_party_memberships_on_party_id"
    t.index ["party_id"], name: "index_party_memberships_one_gm_per_party", unique: true, where: "(role = 0)"
    t.index ["user_id"], name: "index_party_memberships_on_user_id"
    t.check_constraint "role = ANY (ARRAY[0, 1])", name: "party_memberships_role_known"
  end

  create_table "party_prepared_invitees", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id", "user_id"], name: "index_party_prepared_invitees_on_party_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_party_prepared_invitees_on_user_id"
  end

  create_table "races", force: :cascade do |t|
    t.bigint "universe_id", null: false
    t.bigint "source_universe_id"
    t.string "name", null: false
    t.text "own_skill", null: false
    t.integer "strength_modifier", default: 0, null: false
    t.integer "dexterity_modifier", default: 0, null: false
    t.integer "constitution_modifier", default: 0, null: false
    t.integer "intelligence_modifier", default: 0, null: false
    t.integer "wisdom_modifier", default: 0, null: false
    t.integer "charisma_modifier", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_universe_id"], name: "index_races_on_source_universe_id"
    t.index ["universe_id"], name: "index_races_on_universe_id"
    t.check_constraint "btrim(name::text) <> ''::text", name: "races_name_not_blank"
    t.check_constraint "btrim(own_skill) <> ''::text", name: "races_own_skill_not_blank"
  end

  create_table "skills", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_skills_on_lower_name", unique: true
    t.check_constraint "btrim(name::text) <> ''::text", name: "skills_name_not_blank"
  end

  create_table "token_positions", force: :cascade do |t|
    t.bigint "map_state_id", null: false
    t.bigint "character_id", null: false
    t.integer "x", null: false
    t.integer "y", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id"], name: "index_token_positions_on_character_id", unique: true
    t.index ["map_state_id", "x", "y"], name: "index_token_positions_on_map_state_id_and_x_and_y", unique: true
    t.index ["map_state_id"], name: "index_token_positions_on_map_state_id"
    t.check_constraint "x >= 0 AND y >= 0", name: "token_positions_coordinates_not_negative"
  end

  create_table "tv_links", force: :cascade do |t|
    t.bigint "party_id", null: false
    t.string "secret_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id"], name: "index_tv_links_on_party_id"
    t.index ["party_id"], name: "index_tv_links_one_unrevoked_per_party", unique: true, where: "(revoked_at IS NULL)"
    t.index ["secret_digest"], name: "index_tv_links_on_secret_digest", unique: true
  end

  create_table "universes", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "official", default: false, null: false
    t.bigint "owner_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id"], name: "index_universes_on_owner_id"
    t.check_constraint "official = (owner_id IS NULL)", name: "universes_official_iff_no_owner"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "pseudo", null: false
    t.string "readable_id", null: false
    t.integer "failed_attempts", default: 0, null: false
    t.datetime "locked_at"
    t.datetime "deleted_at"
    t.string "theme_preference", default: "system", null: false
    t.string "dice_color", default: "accent", null: false
    t.string "dice_finish", default: "mat", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["readable_id"], name: "index_users_on_readable_id", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.check_constraint "dice_color::text = ANY (ARRAY['accent'::character varying, 'graphite'::character varying, 'ivory'::character varying, 'forest'::character varying, 'midnight'::character varying, 'blood'::character varying, 'amber'::character varying, 'violet'::character varying]::text[])", name: "users_dice_color_known"
    t.check_constraint "dice_finish::text = ANY (ARRAY['mat'::character varying, 'verre'::character varying, 'metal'::character varying, 'nacre'::character varying]::text[])", name: "users_dice_finish_known"
    t.check_constraint "theme_preference::text = ANY (ARRAY['system'::character varying, 'light'::character varying, 'dark'::character varying]::text[])", name: "users_theme_preference_known"
  end

  add_foreign_key "armories", "universes", column: "source_universe_id", on_delete: :restrict
  add_foreign_key "armories", "universes", on_delete: :restrict
  add_foreign_key "armory_jobs", "armories", on_delete: :cascade
  add_foreign_key "armory_jobs", "jobs", on_delete: :restrict
  add_foreign_key "armory_races", "armories", on_delete: :cascade
  add_foreign_key "armory_races", "races", on_delete: :restrict
  add_foreign_key "channel_presences", "parties", on_delete: :cascade
  add_foreign_key "channel_presences", "users", on_delete: :cascade
  add_foreign_key "characters", "jobs", on_delete: :restrict
  add_foreign_key "characters", "parties", on_delete: :restrict
  add_foreign_key "characters", "races", on_delete: :restrict
  add_foreign_key "characters", "skills", column: "bonus_skill_id", on_delete: :restrict
  add_foreign_key "characters", "users", on_delete: :restrict
  add_foreign_key "combat_participants", "characters"
  add_foreign_key "combat_participants", "combats"
  add_foreign_key "combat_participants", "creature_tokens"
  add_foreign_key "combats", "combat_participants", column: "current_participant_id", on_delete: :nullify
  add_foreign_key "combats", "parties"
  add_foreign_key "creature_tokens", "creatures"
  add_foreign_key "creature_tokens", "map_states"
  add_foreign_key "creatures", "universes", column: "source_universe_id", on_delete: :restrict
  add_foreign_key "creatures", "universes", on_delete: :restrict
  add_foreign_key "dice_rolls", "parties", on_delete: :restrict
  add_foreign_key "dice_rolls", "users", on_delete: :restrict
  add_foreign_key "game_session_attendances", "game_sessions", on_delete: :cascade
  add_foreign_key "game_session_attendances", "party_memberships", on_delete: :restrict
  add_foreign_key "game_session_response_tokens", "game_sessions", on_delete: :cascade
  add_foreign_key "game_session_response_tokens", "party_memberships", on_delete: :cascade
  add_foreign_key "game_sessions", "parties", on_delete: :restrict
  add_foreign_key "game_sessions", "users", column: "author_id", on_delete: :restrict
  add_foreign_key "jobs", "universes", column: "source_universe_id", on_delete: :restrict
  add_foreign_key "jobs", "universes", on_delete: :restrict
  add_foreign_key "map_states", "parties", on_delete: :restrict
  add_foreign_key "notification_preferences", "users", on_delete: :cascade
  add_foreign_key "parties", "universes", on_delete: :restrict
  add_foreign_key "party_invitations", "parties", on_delete: :restrict
  add_foreign_key "party_invitations", "users", column: "creator_id", on_delete: :restrict
  add_foreign_key "party_invitations", "users", column: "invited_user_id", on_delete: :restrict
  add_foreign_key "party_memberships", "parties", on_delete: :restrict
  add_foreign_key "party_memberships", "users", on_delete: :restrict
  add_foreign_key "party_prepared_invitees", "parties", on_delete: :cascade
  add_foreign_key "party_prepared_invitees", "users", on_delete: :cascade
  add_foreign_key "races", "universes", column: "source_universe_id", on_delete: :restrict
  add_foreign_key "races", "universes", on_delete: :restrict
  add_foreign_key "token_positions", "characters", on_delete: :restrict
  add_foreign_key "token_positions", "map_states", on_delete: :restrict
  add_foreign_key "tv_links", "parties", on_delete: :restrict
  add_foreign_key "universes", "users", column: "owner_id", on_delete: :restrict
end
