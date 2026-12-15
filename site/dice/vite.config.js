import { fileURLToPath } from "node:url"
import { defineConfig } from "vite"

const here = (path) => fileURLToPath(new URL(path, import.meta.url))

// Builds the dice bundle of the showcase into <dir>/dice (the directory is given by SITE_DICE_OUT).
// The application's tray engine is bundled as it is; only `three` is swapped for the tray-less variant.
export default defineConfig({
  root: here("."),
  base: "./",
  publicDir: false,
  resolve: {
    alias: [
      { find: /^three$/, replacement: here("./three-tray-less.js") },
      { find: "three-original", replacement: here("../../node_modules/three/build/three.module.js") },
    ],
  },
  worker: { format: "es" },
  build: {
    outDir: process.env.SITE_DICE_OUT,
    emptyOutDir: true,
    target: "es2022",
    modulePreload: false,
    chunkSizeWarningLimit: 900,
    rollupOptions: {
      input: { dice: here("./entry.js") },
      preserveEntrySignatures: "exports-only",
      output: { entryFileNames: "[name].js", chunkFileNames: "[name]-[hash].js", assetFileNames: "assets/[name]-[hash][extname]" },
    },
  },
})
