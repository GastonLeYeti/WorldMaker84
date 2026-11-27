import { defineConfig } from "vite"
import react from "@vitejs/plugin-react"
import ruby from "vite-plugin-ruby"

// The dev server port is set by bin/dev through VITE_RUBY_PORT (derived from
// the worktree); there is no fixed default shared between worktrees.
export default defineConfig({
  plugins: [ruby(), react()],
  // Konva and React weigh about 570 kB together; the island is the only bundle.
  build: { chunkSizeWarningLimit: 700 },
  test: {
    environment: "jsdom",
    setupFiles: ["./test-setup.js"],
    // vite-plugin-ruby sets the Vite root to app/frontend.
    include: ["**/*.test.{js,jsx}"],
  },
})
