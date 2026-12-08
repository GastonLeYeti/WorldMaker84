require "rails_helper"

# Acceptance (ticket "Modèle de données du planning"): notification settings
# per category. Contract: spec/support/planning_helpers.rb.
RSpec.describe "Planning: notification preferences" do
  include PlanningHelpers

  let(:account_a) { create(:user) }
  let(:account_b) { create(:user) }

  describe "the five categories" do
    it "are exactly: session notifications, 24 h reminder, player response, invitation, follow-up" do
      expect(category_keys.size).to eq(5)
      %i[sessions reminder response invitation follow_up].each do |name|
        expect(category_key(name)).not_to be_nil, "no category for #{name}"
      end
    end

    it "have no category named after a proposed session (the category is 'notification de séances')" do
      expect(category_keys.grep(/propos/)).to be_empty
    end

    it "accepts one setting per category for an account" do
      category_keys.each do |key|
        expect(NotificationPreference.create!(user: account_a, category: key, enabled: false)).to be_persisted
      end
    end
  end

  describe "an unknown category" do
    it "is refused by the model" do
      expect(refused_by_model? { NotificationPreference.create!(user: account_a, category: "newsletter", enabled: true) }).to be(true)
    end

    it "is refused by the database" do
      expect { insert_preference_sql(user: account_a, category: stored_out_of_list(NotificationPreference, :category)) }
        .to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "a duplicate (same account, same category)" do
    let(:key) { category_key(:reminder) }

    before { NotificationPreference.create!(user: account_a, category: key, enabled: false) }

    it "is refused by the model" do
      expect(refused_by_model? { NotificationPreference.create(user: account_a, category: key, enabled: true) }).to be(true)
    end

    it "is refused by the database" do
      expect { insert_preference_sql(user: account_a, category: stored(NotificationPreference, :category, key)) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "keeps the existing setting unchanged" do
      refused_by_model? { NotificationPreference.create(user: account_a, category: key, enabled: true) }

      expect(NotificationPreference.where(user: account_a, category: key).pluck(:enabled)).to eq([ false ])
    end
  end

  describe "settings of other accounts" do
    it "are not modified when an account records its own" do
      category_keys.each { |key| NotificationPreference.create!(user: account_b, category: key, enabled: true) }

      category_keys.each { |key| NotificationPreference.create!(user: account_a, category: key, enabled: false) }

      expect(NotificationPreference.where(user: account_b).pluck(:enabled)).to all(be(true))
      expect(NotificationPreference.where(user: account_b).count).to eq(category_keys.size)
    end
  end

  describe "defaults: all five categories are enabled for a new account" do
    it "reads true for each category with no stored setting" do
      account = create(:user)

      expect(NotificationPreference.where(user: account)).to be_empty
      category_keys.each { |key| expect(account.notification_enabled?(key)).to be(true), "#{key} not enabled by default" }
    end

    it "disables one category without touching the four others" do
      account = create(:user)

      NotificationPreference.create!(user: account, category: category_key(:reminder), enabled: false)

      expect(account.notification_enabled?(category_key(:reminder))).to be(false)
      (category_keys - [ category_key(:reminder) ]).each { |key| expect(account.notification_enabled?(key)).to be(true) }
    end

    it "does not make a disabled category of one account leak to another" do
      NotificationPreference.create!(user: account_a, category: category_key(:invitation), enabled: false)

      expect(account_b.notification_enabled?(category_key(:invitation))).to be(true)
    end

    it "enables again a category the account turned back on" do
      NotificationPreference.create!(user: account_a, category: category_key(:sessions), enabled: false)

      NotificationPreference.find_by!(user: account_a, category: category_key(:sessions)).update!(enabled: true)

      expect(account_a.notification_enabled?(category_key(:sessions))).to be(true)
    end
  end
end
