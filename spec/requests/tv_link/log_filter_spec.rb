require "rails_helper"

# The secret of a TV link is in the path of /tv/:slug: the request logger must
# never print it (filtered_path is what Rails::Rack::Logger logs).
RSpec.describe "TV link secret in the request log", type: :request do
  def filtered_path_of(path)
    env = Rack::MockRequest.env_for(path).merge(Rails.application.env_config)
    ActionDispatch::Request.new(env).filtered_path
  end

  it "replaces the slug of the TV page" do
    expect(filtered_path_of("/tv/2026-10-08-les-brumes-#{'a' * 40}")).to eq("/tv/[FILTERED]")
  end

  it "replaces the token of an attendance link" do
    expect(filtered_path_of("/seances/reponse/#{'c' * 64}")).to eq("/seances/reponse/[FILTERED]")
  end

  it "keeps the query string filtering of the other paths" do
    expect(filtered_path_of("/profil?x=1")).to eq("/profil?x=1")
  end

  it "filters the secret presented to the cable" do
    expect(filtered_path_of("/cable?tv_secret=#{'b' * 40}")).to include("tv_secret=[FILTERED]")
  end
end
