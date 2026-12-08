# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# Global skill pool: one label per entry of seeds/skills.yml. Creates the missing
# skills only; never renames nor deletes one (sheets may reference them). The
# lookup ignores case, as the unique index is on lower(name).
YAML.safe_load_file(Rails.root.join("seeds/skills.yml")).fetch("skills").each do |label|
  next if Skill.where("lower(name) = lower(?)", label).exists?

  Skill.create!(name: label)
end

# Official universes: one folder per universe under seeds/ (see UniverseSeedLoader).
UniverseSeedLoader.load_all!
