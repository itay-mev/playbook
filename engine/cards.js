import catalog from '../resources/coaching.json' with { type: 'json' }

export const cardTypes = {
  offense: ['Offensive Scheme', 'Install one offense at a stoppage. It stays until replaced.', '#086576'],
  defense: ['Defensive Scheme', 'Install one defense at a stoppage. It stays until replaced.', '#a33226'],
  assignment: ['Assignment', 'Give a player a job. Reset clears Assignments.', '#62387e'],
  adjustment: ['Adjustment', 'Change how players execute the game plan.', '#226448'],
  play: ['Play', 'Call an action for the next offense. Green Light waits for an open three.', '#b44a0c'],
  action: ['Coaching Action', 'Manage your hand immediately without installing a scheme.', '#866006'],
}
export const rewardGroups = [['offense', 'defense'], ['assignment', 'adjustment'], ['play', 'action']]

export function starterDeck(id, alternate = false) {
  const coach = catalog.coaches[id]
  return [...catalog.base_deck, ...(alternate ? coach.alternate : coach).grants]
}

export const cardChallenges = {
  draw_it_up: ['Win three campaign games.', (career) => career.wins >= 3],
  crash_the_glass: ['Win the Island Invitational.', (career) => career.trophies > 0],
  alley_oop: ['Win the Conference Championship.', (career) => career.conference > 0],
}
export function cardAvailable(id, profile) {
  return !cardChallenges[id] || profile?.cards?.includes(id) === true
}
