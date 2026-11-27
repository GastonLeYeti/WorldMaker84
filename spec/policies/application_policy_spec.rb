require "rails_helper"

# Acceptance: deny-by-default base policy (ticket "Mettre en place Pundit",
# criterion 3).
RSpec.describe "ApplicationPolicy" do
  include AccountsHelpers

  let(:record) { create_user(email: "someone@example.com") }
  let(:any_user) { create_user(email: "player@example.com") }

  %i[index? show? create? update? destroy?].each do |action|
    it "denies #{action} to a signed-in user" do
      expect(ApplicationPolicy.new(any_user, record).public_send(action)).to be(false)
    end

    it "denies #{action} when there is no user" do
      expect(ApplicationPolicy.new(nil, record).public_send(action)).to be(false)
    end
  end

  it "denies the form variants new? and edit? as well" do
    policy = ApplicationPolicy.new(any_user, record)

    expect([ policy.new?, policy.edit? ]).to eq([ false, false ])
  end

  it "returns no record from its scope for a signed-in user, even when records exist" do
    record
    resolved = ApplicationPolicy::Scope.new(any_user, User).resolve

    expect(resolved.to_a).to be_empty
  end

  it "returns no record from its scope when there is no user" do
    record
    resolved = ApplicationPolicy::Scope.new(nil, User).resolve

    expect(resolved.to_a).to be_empty
  end
end
