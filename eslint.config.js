import js from "@eslint/js"
import globals from "globals"
import react from "eslint-plugin-react"
import reactHooks from "eslint-plugin-react-hooks"

export default [
  { ignores: ["public/**", "node_modules/**"] },
  { settings: { react: { version: "detect" } } },
  js.configs.recommended,
  react.configs.flat.recommended,
  react.configs.flat["jsx-runtime"],
  reactHooks.configs.flat.recommended,
  {
    files: ["app/frontend/**/*.{js,jsx}"],
    languageOptions: { globals: { ...globals.browser } },
    rules: { "react/prop-types": "off" },
  },
  {
    files: ["app/frontend/**/*.test.{js,jsx}"],
    languageOptions: { globals: { ...globals.node } },
  },
]
