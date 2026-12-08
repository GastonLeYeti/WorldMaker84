FactoryBot.define do
  factory :user do
    sequence(:pseudo) { |n| "Player#{n}" }
    sequence(:email) { |n| "account#{n}@example.com" }
    password { "correct horse battery staple" }
    password_confirmation { password }
  end
end
