# frozen_string_literal: true

require "rails_helper"

# The CSRF token of an access-card form is the one form_with generates: the
# former explicit_csrf_token option no longer exists.
RSpec.describe AccessCardComponent, type: :component do
  it "refuses the removed explicit_csrf_token option" do
    expect { described_class.new(step: :sign_in, explicit_csrf_token: true) }.to raise_error(ArgumentError, /explicit_csrf_token/)
  end
end
