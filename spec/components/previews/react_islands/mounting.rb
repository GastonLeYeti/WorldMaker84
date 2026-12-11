module ReactIslands
  # Shared by the previews of the React components: renders the mount point
  # of one component with its example props.
  module Mounting
    private

    def mount(name, props = {}, stub = {})
      render IslandMount.new(name: name, props: props, stub: stub)
    end

    # Same, on the scene and veil of the party layout (map and TV screens).
    def mount_on_scene(name, props = {}, stub = {})
      render IslandMount.new(name: name, props: props, stub: stub, scene: true)
    end

    def samples
      Samples
    end
  end
end
