require "rails_helper"

# Acceptance (dice style preference): each account has a dice colour (one of
# eight named hues) and a finish (mat, verre, metal, nacre). Default accent +
# mat. Anything else is refused by the model and by CHECK constraints.
RSpec.describe "User dice style", type: :model do
  MODEL_DICE_COLORS = %w[accent graphite ivory forest midnight blood amber violet].freeze
  MODEL_DICE_FINISHES = %w[mat verre metal nacre].freeze

  it "has dice_color and dice_finish columns, NOT NULL" do
    columns = User.columns_hash
    expect(columns.values_at("dice_color", "dice_finish").compact.size).to eq(2)
    expect(columns["dice_color"].null).to be(false)
    expect(columns["dice_finish"].null).to be(false)
  end

  it "defaults to accent and mat for a new account" do
    user = create(:user)
    expect([ user.dice_color, user.dice_finish ]).to eq(%w[accent mat])
  end

  it "defaults to accent and mat in the database for a directly inserted row" do
    User.insert!({ email: "dice@example.test", encrypted_password: "x", pseudo: "Dicey",
                   readable_id: "#DIC-0001", created_at: Time.current, updated_at: Time.current })
    row = User.find_by!(email: "dice@example.test")
    expect([ row.read_attribute(:dice_color), row.read_attribute(:dice_finish) ]).to eq(%w[accent mat])
  end

  MODEL_DICE_COLORS.each do |color|
    it "accepts the colour #{color}" do
      expect(build(:user, dice_color: color)).to be_valid
    end
  end

  MODEL_DICE_FINISHES.each do |finish|
    it "accepts the finish #{finish}" do
      expect(build(:user, dice_finish: finish)).to be_valid
    end
  end

  [ "pink", "", "ACCENT", "accent ", "--dice-accent", "mat" ].each do |value|
    it "refuses the colour #{value.inspect} in the model" do
      user = build(:user, dice_color: value)
      expect(user).not_to be_valid
      expect(user.errors[:dice_color]).to be_present
    end

    it "refuses the colour #{value.inspect} in the database (check constraint)" do
      user = create(:user)
      expect {
        User.transaction(requires_new: true) { User.where(id: user.id).update_all(dice_color: value) }
      }.to raise_error(ActiveRecord::StatementInvalid, /check|dice_color/i)
      expect(User.find(user.id).dice_color).to eq("accent")
    end
  end

  [ "shiny", "", "MAT", "mat ", "metal2", "accent" ].each do |value|
    it "refuses the finish #{value.inspect} in the model" do
      user = build(:user, dice_finish: value)
      expect(user).not_to be_valid
      expect(user.errors[:dice_finish]).to be_present
    end

    it "refuses the finish #{value.inspect} in the database (check constraint)" do
      user = create(:user)
      expect {
        User.transaction(requires_new: true) { User.where(id: user.id).update_all(dice_finish: value) }
      }.to raise_error(ActiveRecord::StatementInvalid, /check|dice_finish/i)
      expect(User.find(user.id).dice_finish).to eq("mat")
    end
  end

  it "refuses NULL colour and NULL finish in the database" do
    user = create(:user)
    %i[dice_color dice_finish].each do |column|
      expect {
        User.transaction(requires_new: true) { User.where(id: user.id).update_all(column => nil) }
      }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  it "refuses a nil colour in the model" do
    expect(build(:user, dice_color: nil)).not_to be_valid
  end

  it "keeps the frontend palette in sync: the eight hues and four finishes are the accepted lists" do
    js = Rails.root.join("app/frontend/components/dice/diceStyle.js").read
    expect(js.scan(/DICE_COLORS = \[(.*?)\]/m).flatten.first.scan(/"(\w+)"/).flatten).to eq(MODEL_DICE_COLORS)
    expect(js.scan(/DICE_FINISHES = \[(.*?)\]/m).flatten.first.scan(/"(\w+)"/).flatten).to eq(MODEL_DICE_FINISHES)
  end
end
