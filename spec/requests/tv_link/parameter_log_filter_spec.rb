require "rails_helper"

# Regression: the request log (Started, Processing, Parameters, rendering lines)
# must never contain the secret carried by /tv/:slug.
RSpec.describe "TV link secret in the Rails request log", type: :request do
  let(:secret) { SecureRandom.alphanumeric(40) }
  let(:slug) { "2026-10-08-les-brumes-#{secret}" }

  def captured_log
    io = StringIO.new
    logger = ActiveSupport::Logger.new(io)
    old = [ Rails.logger, ActionController::Base.logger, ActionView::Base.logger ]
    Rails.logger = ActionController::Base.logger = ActionView::Base.logger = logger
    ActiveSupport::LogSubscriber.logger = logger
    yield
    io.string
  ensure
    Rails.logger, ActionController::Base.logger, ActionView::Base.logger = old
    ActiveSupport::LogSubscriber.logger = nil
  end

  it "never prints the secret of an unknown link" do
    log = captured_log { get "/tv/#{slug}" }

    expect(log).to include("TvScreensController#show")
    expect(log).not_to include(secret)
  end

  it "filters the slug parameter line" do
    log = captured_log { get "/tv/#{slug}" }

    expect(log).to match(/Parameters: \{"slug" => "\[FILTERED\]"\}/)
  end
end
