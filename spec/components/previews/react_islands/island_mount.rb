module ReactIslands
  # Mount point of a React preview: the Vite "lookbook" entry finds it by
  # data-react-preview and mounts the component with +props+. +stub+ scripts
  # the offline doubles: `cable` (messages the channel broadcasts) and
  # `routes` (answers of the server); nothing else reaches the network.
  class IslandMount < ViewComponent::Base
    def initialize(name:, props: {}, stub: {}, scene: false)
      @name = name
      @props = props
      @stub = stub
      @scene = scene
    end

    def call
      safe_join([ scene_tags, mount_point, vite_tags ])
    end

    private

    # Screens held above the world (map, TV) are shown on the same scene and
    # veil as in the party layout.
    def scene_tags
      return unless @scene

      safe_join([ tag.div(class: "ds-scene", aria: { hidden: true }), tag.div(class: "ds-veil", aria: { hidden: true }) ])
    end

    def mount_point
      tag.div(data: { react_preview: @name, preview_props: @props.to_json, preview_stub: @stub.to_json })
    end

    def vite_tags
      safe_join([ helpers.vite_client_tag, helpers.vite_react_refresh_tag, helpers.vite_javascript_tag("lookbook") ])
    end
  end
end
