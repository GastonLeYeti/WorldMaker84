require "rails_helper"

# Acceptance (ticket "Réglages de notification : nouvelle catégorie relance"):
# a fifth e-mail notification category, the automatic follow-up sent to the
# players who have not answered a session. Contract asked of the developer:
# the `NotificationPreference#category` enum gains the key `follow_up`, stored
# as "follow_up", accepted by the model and by the database check constraint;
# like the four others it is enabled when no setting is stored.
# Helpers and enum key lookup: spec/support/planning_helpers.rb.
RSpec.describe "Notification preferences: follow-up category" do
  include PlanningHelpers

  let(:account) { create(:user) }
  let(:other_account) { create(:user) }
  let(:follow_up) { category_key(:follow_up) }
  let(:other_keys) { category_keys - [ follow_up ] }

  describe "the follow-up category" do
    it "exists, distinct from the session notifications and the 24 h reminder" do
      expect(follow_up).to eq("follow_up")
      expect(follow_up).not_to eq(category_key(:sessions))
      expect(follow_up).not_to eq(category_key(:reminder))
    end

    it "has a French label next to the other category labels" do
      label = I18n.t("activerecord.attributes.notification_preference.categories.#{follow_up}",
                     locale: :fr, raise: true)

      expect(label).to match(/relance/i)
    end
  end

  describe "a category that is not one of the five known ones is refused by the model, then by a direct SQL insertion" do
    it "accepts a follow-up setting through the model" do
      expect(NotificationPreference.create!(user: account, category: follow_up, enabled: false)).to be_persisted
    end

    it "accepts a follow-up setting through a direct SQL insertion (the database constraint knows it)" do
      insert_preference_sql(user: account, category: stored(NotificationPreference, :category, follow_up), enabled: false)

      expect(NotificationPreference.where(user: account, category: follow_up).pluck(:enabled)).to eq([ false ])
    end

    it "refuses an unknown category through the model" do
      expect(refused_by_model? { NotificationPreference.create!(user: account, category: "newsletter", enabled: true) })
        .to be(true)
    end

    it "refuses an unknown category through a direct SQL insertion" do
      expect { insert_preference_sql(user: account, category: stored_out_of_list(NotificationPreference, :category)) }
        .to raise_error(ActiveRecord::StatementInvalid)
      expect(NotificationPreference.where(user: account)).to be_empty
    end

    it "refuses through a direct SQL insertion a near miss of the follow-up key" do
      expect { insert_preference_sql(user: account, category: "follow_up_48h") }
        .to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "uniqueness per account and category: a second follow-up setting of an account is refused, " \
           "the follow-up setting of another account is accepted" do
    before { NotificationPreference.create!(user: account, category: follow_up, enabled: false) }

    it "refuses a second follow-up setting of the same account through the model" do
      expect(refused_by_model? { NotificationPreference.create(user: account, category: follow_up, enabled: true) })
        .to be(true)
      expect(NotificationPreference.where(user: account, category: follow_up).pluck(:enabled)).to eq([ false ])
    end

    it "refuses a second follow-up setting of the same account through a direct SQL insertion" do
      expect { insert_preference_sql(user: account, category: stored(NotificationPreference, :category, follow_up)) }
        .to raise_error(ActiveRecord::RecordNotUnique)
      expect(NotificationPreference.where(user: account, category: follow_up).count).to eq(1)
    end

    it "accepts the follow-up setting of another account" do
      expect(NotificationPreference.create!(user: other_account, category: follow_up, enabled: true)).to be_persisted
      expect(NotificationPreference.where(category: follow_up).count).to eq(2)
    end
  end

  describe "an account with no stored setting: the follow-up category is enabled by default, like the four others" do
    it "reads true for follow-up and for each other category" do
      expect(NotificationPreference.where(user: account)).to be_empty
      expect(account.notification_enabled?(follow_up)).to be(true)
      expect(account.notification_enabled?(:follow_up)).to be(true)
      other_keys.each { |key| expect(account.notification_enabled?(key)).to be(true), "#{key} not enabled by default" }
    end
  end

  describe "independent categories" do
    it "disables follow-up for the first account only, keeps its other categories enabled, " \
       "and keeps follow-up enabled for a second account that turned off the 24 h reminder" do
      NotificationPreference.create!(user: account, category: follow_up, enabled: false)
      NotificationPreference.create!(user: account, category: category_key(:reminder), enabled: true)
      NotificationPreference.create!(user: account, category: category_key(:sessions), enabled: true)
      NotificationPreference.create!(user: other_account, category: category_key(:reminder), enabled: false)

      expect(account.notification_enabled?(follow_up)).to be(false)
      other_keys.each { |key| expect(account.notification_enabled?(key)).to be(true), "#{key} disabled with follow-up" }
      expect(other_account.notification_enabled?(category_key(:reminder))).to be(false)
      expect(other_account.notification_enabled?(follow_up)).to be(true)
    end

    it "keeps follow-up enabled when every other category of the account is disabled" do
      other_keys.each { |key| NotificationPreference.create!(user: account, category: key, enabled: false) }

      expect(account.notification_enabled?(follow_up)).to be(true)
    end

    it "keeps every other category enabled when only follow-up is disabled" do
      NotificationPreference.create!(user: account, category: follow_up, enabled: false)

      other_keys.each { |key| expect(account.notification_enabled?(key)).to be(true) }
    end
  end
end
