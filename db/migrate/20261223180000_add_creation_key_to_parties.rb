# Key of the creation form a party was created from: a second submission of
# the same form (double click, resent request) finds the party instead of
# creating another one. Unique, so that two concurrent submissions cannot both
# write a party.
class AddCreationKeyToParties < ActiveRecord::Migration[8.1]
  def change
    add_column :parties, :creation_key, :string
    add_index :parties, :creation_key, unique: true
  end
end
