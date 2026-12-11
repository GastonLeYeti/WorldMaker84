# Adds the "follow_up" category (automatic reminder to players who have not
# answered a session) to the closed list of notification categories.
class AddFollowUpToNotificationCategories < ActiveRecord::Migration[8.1]
  OLD_CATEGORIES = %w[sessions reminder_24h player_response invitation].freeze
  NEW_CATEGORIES = (OLD_CATEGORIES + %w[follow_up]).freeze
  CONSTRAINT = "notification_preferences_category_known"

  def up
    replace_constraint(NEW_CATEGORIES)
  end

  def down
    execute "DELETE FROM notification_preferences WHERE category = 'follow_up'"
    replace_constraint(OLD_CATEGORIES)
  end

  private

  def replace_constraint(categories)
    remove_check_constraint :notification_preferences, name: CONSTRAINT
    list = categories.map { |c| "'#{c}'" }.join(", ")
    add_check_constraint :notification_preferences, "category IN (#{list})", name: CONSTRAINT
  end
end
