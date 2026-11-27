require "rails_helper"

# Acceptance (Trello GRKN6QQO "Nom de personnage saisi à la création de fiche
# et affiché sur le pion"), model side of criteria 1 and 4. Rule [TRANCHÉ] by
# the client on 22/11/2026: at most 30 characters, counted once the leading
# and trailing spaces are removed (30 accepted, 31 refused).
# Contract: spec/factories/characters.rb.
RSpec.describe "Character name", type: :model do
  let(:party) { create(:party) }

  def sheet_named(name)
    build(:character, party: party).tap { |character| character.name = name }
  end

  it "names the bound Character::NAME_MAX_LENGTH, equal to 30" do
    expect(Character::NAME_MAX_LENGTH).to eq(30)
  end

  describe "criterion 1: a sheet without a name, with an empty name, with spaces only, or with 31 characters " \
           "or more once the edge spaces are removed is refused; 30 characters after stripping are accepted" do
    {
      "without a name (nil)" => nil,
      "with an empty name" => "",
      "with spaces only" => "     ",
      "with tabs and new lines only" => "\t \n ",
      "with 31 characters" => "a" * 31,
      "with 31 characters surrounded by spaces" => "  #{'b' * 31}  ",
      "with 40 characters" => "c" * 40
    }.each do |label, name|
      it "refuses a sheet #{label}, under the name key, and writes nothing" do
        character = sheet_named(name)

        expect { character.save }.not_to change(Character, :count)
        expect(character.errors[:name]).not_to be_empty
        expect(character.errors.full_messages_for(:name).join(" ")).not_to match(/translation missing/i)
      end
    end

    it "accepts exactly 30 characters (boundary: 30 accepted, 31 refused)" do
      expect(sheet_named("d" * 30).save).to be(true)
      expect(sheet_named("d" * 31).save).to be(false)
    end

    it "accepts 30 characters surrounded by spaces, although the raw value counts 34" do
      character = sheet_named("  #{'e' * 30}  ")

      expect(character.save).to be(true)
      expect(character.reload.name).to eq("e" * 30)
    end

    it "counts characters, not bytes: 30 accented letters are accepted, 31 refused" do
      expect(sheet_named("é" * 30).save).to be(true)
      expect(sheet_named("é" * 31).save).to be(false)
    end
  end

  describe "criterion 4: the name is kept without its edge spaces" do
    it "stores the name stripped of its leading and trailing spaces, inner spaces kept" do
      character = sheet_named("   Ysolde la Grise  ")
      character.save!

      expect(character.reload.name).to eq("Ysolde la Grise")
    end
  end
end
