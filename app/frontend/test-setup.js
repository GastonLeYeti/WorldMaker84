import { cleanup } from "@testing-library/react"
import { afterEach } from "vitest"
import "vitest-canvas-mock"

// Unmount what a test rendered, so that tests never see each other's DOM.
afterEach(() => cleanup())
