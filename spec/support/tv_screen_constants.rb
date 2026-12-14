require_relative "tv_screen_helpers"

# The TV screen specs name these constants without a namespace, from inside
# example blocks, where lexical lookup only reaches the top level: expose them
# there (same values as TvScreenHelpers).
ROLL_KEYS = TvScreenHelpers::ROLL_KEYS unless defined?(ROLL_KEYS)
PAWN_KEYS = TvScreenHelpers::PAWN_KEYS unless defined?(PAWN_KEYS)
FORBIDDEN_KEYS = TvScreenHelpers::FORBIDDEN_KEYS unless defined?(FORBIDDEN_KEYS)
