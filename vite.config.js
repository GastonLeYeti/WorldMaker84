import { fileURLToPath, URL } from "node:url"
import { defineConfig } from "vite"
import react from "@vitejs/plugin-react"
import ruby from "vite-plugin-ruby"

// The dev server port is set by bin/dev through VITE_RUBY_PORT (derived from
// the worktree); there is no fixed default shared between worktrees.
export default defineConfig({
  plugins: [ruby(), react()],
  // Konva and React weigh about 570 kB together; three.js (about 750 kB) is a lazy chunk loaded when the dice popup opens.
  build: { chunkSizeWarningLimit: 800 },
  test: {
    environment: "jsdom",
    setupFiles: ["./test-setup.js"],
    // vite-plugin-ruby sets the Vite root to app/frontend.
    include: ["**/*.test.{js,jsx}"],
    // The Stimulus controllers are served through the importmap: their bare
    // imports are resolved here for the tests only.
    alias: {
      "@hotwired/stimulus": fileURLToPath(new URL("app/frontend/test-support/stimulus.js", import.meta.url)),
      guestList: fileURLToPath(new URL("app/frontend/lib/guestList.js", import.meta.url)),
    },
  },
})
