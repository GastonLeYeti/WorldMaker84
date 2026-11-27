FactoryBot.define do
  factory :party do
    sequence(:name) { |n| "Campaign #{n}" }
    universe { association :universe }

    # Generation status traits. The status is set by the factory (server side),
    # like the generation jobs will do; the enum keys are looked up so that the
    # specs never spell them.
    trait :generating do
      status { Party.statuses.keys.find { |key| key.match?(/\A(generating|en_generation)\z/) } }
    end

    trait :ready do
      status { Party.statuses.keys.find { |key| key.match?(/\A(ready|prete)\z/) } }
    end

    trait :failed do
      status { Party.statuses.keys.find { |key| key.match?(/\A(failed|failure|echec)\z/) } }
    end
  end
end
