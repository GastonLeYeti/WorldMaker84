require "rails_helper"

# Acceptance (account theme preference): the preference is private to the
# account and appears in no projection shown to other members.
RSpec.describe "Theme preference privacy", type: :contract do
  include ThemePreferenceHelpers
  it "is not an entry of the public account projection" do
    user = themed_user("dark")
    projected = PublicAccountProjection.call(user)
    expect(projected.keys).to eq(%i[pseudo readable_id])
    expect(projected.to_s).not_to include("dark")
  end

  it "is not an entry of the projected list of players" do
    users = [ themed_user("dark"), themed_user("light") ]
    expect(PublicAccountProjection.call(users).flat_map(&:keys).uniq).to eq(%i[pseudo readable_id])
  end

  it "is never referenced by a projection source" do
    sources = Rails.root.glob("app/projections/**/*.rb").map(&:read).join("\n")
    expect(sources).not_to match(/theme/i)
  end

  it "is not part of the public account allow-list" do
    expect(PublicAccountProjection::PUBLIC_ATTRIBUTES.map(&:to_s)).not_to include(*%w[theme theme_preference])
  end
end
