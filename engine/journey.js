import { catalog } from './game.js'

// Each column is one fork before the next fixture. Always rejoin at the arena.
export const maps = [
  {
    name: 'Breakwater Bay',
    forks: [
      ['trial', 'film'],
      ['clinic', 'draw'],
      ['workshop', 'workout'],
      ['clinic', 'trial'],
      ['film', 'workout'],
      ['draw', 'workout'],
    ],
    heights: [132, 179, 130, 94, 145, 156],
  },
  {
    name: 'Summit Pass',
    forks: [
      ['workshop', 'trial'],
      ['film', 'clinic'],
      ['workout', 'draw'],
      ['trial', 'workout'],
      ['workshop', 'clinic'],
      ['film', 'draw'],
    ],
    heights: [195, 142, 95, 143, 123, 82],
  },
  {
    name: 'Midnight City',
    forks: [
      ['trial', 'workout'],
      ['clinic', 'workshop'],
      ['draw', 'trial'],
      ['workout', 'film'],
      ['clinic', 'draw'],
      ['workshop', 'workout'],
    ],
    heights: [125, 89, 147, 184, 136, 98],
  },
]
export const stops = {
  clinic: ['Skills clinic', 'Give one player +3 OVR for the season.', 'M5 4h14v16H5zM8 8h8m-4 3v6m-3-3h6'],
  film: [
    'Film room',
    'Guarantee one card from your deck in your next opening hand.',
    'M3 5h18v14H3zM10 9l5 3-5 3z',
  ],
  trial: [
    'Shooting trial',
    'Pick a player. Three or more makes in five shots earn +4 OVR. Otherwise, +1. Lasts all season.',
    'M4 3h16v9H4zM7 10l2 10h6l2-10M5 10h14M9 15h6',
  ],
  draw: [
    'Extra reps',
    'Open the next game with seven cards instead of five.',
    'M7 5l-4 1 3 14 3-1M10 4h10v15H10zM12 11h6m-3-3v6',
  ],
  workout: [
    'Team workout',
    'Give everyone +5 OVR for the next game only.',
    'M3 9v6m3-9v12m12-12v12m3-9v6M6 12h12',
  ],
  workshop: [
    'Playbook lab',
    'Replace one card with another of the same type for the season.',
    'M4 4h13v16H4zM7 15q0-7 7-7m-3-2 3 2-1 4M20 6v12',
  ],
}
export const leg = (r) => 6 * r.act + r.round
export const visit = (r) => r.journal?.[leg(r)]
export const choices = (r) => maps[r.act].forks[r.round]
export const icon = (id) => '<svg viewBox="0 0 24 24"><path d="' + stops[id][2] + '"/></svg>'

export function trial(r, p) {
  // Fixed per prospect and fixture. Previewing another stop cannot reroll a trial.
  let state = (r.seed + leg(r) * 7919) >>> 0
  for (const c of p.id) state = Math.imul(state ^ c.charCodeAt(0), 16777619) >>> 0
  const chance = Math.min(0.7, 0.54 + (p.skill - 68) * 0.006 + (p.specialty === 'Shooter' ? 0.06 : 0))
  const shots = Array.from({ length: 5 }, () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    return state / 4294967296 < chance
  })
  return { shots, chance }
}
export function resolveStop(r, id, index, replacement) {
  if (r.reward || r.event || r.outcome || visit(r) || !choices(r).includes(id)) return false
  const record = { id }
  let prep = null
  if (id === 'clinic' || id === 'trial') {
    const p = r.roster[index]
    if (!p) return false
    let amount = 3
    if (id === 'trial') {
      record.shots = trial(r, p).shots
      amount = record.shots.filter(Boolean).length >= 3 ? 4 : 1
      record.player = { ...p }
      record.replay = true
    }
    amount = Math.min(99 - p.skill, amount)
    p.skill += amount
    record.note = p.name + ' · +' + amount + ' OVR this season'
  } else if (id === 'workshop') {
    const from = r.deck[index],
      to = catalog.cards[replacement]
    if (!from || !to || replacement === from || catalog.cards[from].kind !== to.kind) return false
    r.deck[index] = replacement
    record.note = catalog.cards[from].name + ' → ' + to.name + ' · Full deck'
  } else if (id === 'film') {
    if (!r.deck[index]) return false
    prep = { pin: r.deck[index] }
    record.note = catalog.cards[prep.pin].name + ' · Opening hand'
  } else if (id === 'draw') {
    prep = { extra: 2 }
    record.note = 'Seven opening cards · Next game'
  } else if (id === 'workout') {
    prep = { boost: 5 }
    record.note = 'Team +5 OVR · Next game'
  } else return false
  r.prep = prep
  r.journal ??= {}
  r.journal[leg(r)] = record
  return true
}
