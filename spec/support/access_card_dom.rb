require "json"
require "open3"

# Runs the real access card Stimulus controller over the HTML of the last
# response, in jsdom (spec/support/access_card_dom/harness.mjs), and returns
# one snapshot per "snapshot" action (Trello nMOwewLL).
#
# Actions: "click:<tab key>", "focus:<tab key>", "key:<KeyboardEvent key>",
# "snapshot:<label>". Tab keys are the `data-tab-key` of the tabs ("sign_in",
# "sign_up").
module AccessCardDom
  HARNESS = File.expand_path("access_card_dom/harness.mjs", __dir__)

  # Snapshots (hashes) taken while performing +actions+ on +html+.
  def drive_access_card(html, actions)
    payload = { html: html, stimulus: stimulus_path, controller: controller_path, actions: actions }.to_json
    output, errors, status = Open3.capture3("node", HARNESS, stdin_data: payload, chdir: Rails.root.to_s)
    raise "access card harness failed:\n#{output}\n#{errors}" unless status.success?

    JSON.parse(output)
  end

  # Stimulus build served by the importmap (stimulus-rails gem).
  def stimulus_path
    Gem.loaded_specs.fetch("stimulus-rails").full_gem_path.then { |root| File.join(root, "app/assets/javascripts/stimulus.js") }
  end

  def controller_path = Rails.root.join("app/javascript/controllers/access_card_controller.js").to_s
end

RSpec.configure { |config| config.include AccessCardDom, :access_card_dom }
