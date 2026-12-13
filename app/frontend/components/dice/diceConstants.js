// Constants shared by the physics (worker) and the renderer (main thread).
// Size of the tray in table units (a grid cell is 1), and its ceiling.
export const ARENA = { w: 14, d: 9, ceil: 10 }
// Duration of one recorded physics step, in seconds.
export const STEP = 1 / 120
