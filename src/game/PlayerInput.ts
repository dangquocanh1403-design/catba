export interface PlayerInputState {
  x: number
  z: number
  sprint: boolean
}

export const playerInput: PlayerInputState = { x: 0, z: 0, sprint: false }

export function setTouchMovement(x: number, z: number) {
  playerInput.x = x
  playerInput.z = z
}

export function setTouchSprint(sprint: boolean) {
  playerInput.sprint = sprint
}
