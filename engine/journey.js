import { catalog } from './game.js'

// Each column is one fork before the next fixture. Always rejoin at the arena.
export const maps = [
  {
    name: 'Island Invitational',
    start: 3,
    forks: [
      ['trial', 'film'],
      ['clinic', 'draw'],
      ['workshop', 'workout'],
      ['locker', 'trial'],
      ['film', 'workout'],
      ['draw', 'workout'],
    ],
  },
  {
    name: 'Conference Championship',
    start: 2,
    forks: [
      ['workshop', 'trial'],
      ['film', 'clinic'],
      ['locker', 'draw'],
      ['trial', 'workout'],
      ['workshop', 'clinic'],
      ['film', 'draw'],
    ],
  },
  {
    name: 'National Championship',
    start: 0,
    forks: [
      ['trial', 'workout'],
      ['clinic', 'locker'],
      ['draw', 'trial'],
      ['workout', 'film'],
      ['clinic', 'draw'],
      ['workshop', 'workout'],
    ],
  },
]
export const stops = {
  locker: ['Team dinner', 'Gain a random permanent Tendency, good or bad. Draw one extra card next game.',
    'M3 3v5q0 3 3 3t3-3V3M6 3v18M20 3q-6 2-6 10h6M20 3v18'],
  clinic: ['Skills clinic', '+3 OVR for one player this season.', 'M5 4h14v16H5zM8 8h8m-4 3v6m-3-3h6'],
  film: ['Film room', 'Choose one opening card.', 'M3 5h18v14H3zM10 9l5 3-5 3z'],
  trial: [
    'Shooting trial',
    '3 of 5 earns +4 OVR this season. Otherwise +1.',
    'M4 3h16v9H4zM7 10l2 10h6l2-10M5 10h14M9 15h6',
  ],
  draw: ['Extra reps', 'Draw two extra opening cards.', 'M7 5l-4 1 3 14 3-1M10 4h10v15H10zM12 11h6m-3-3v6'],
  workout: ['Team workout', 'Team +5 OVR for one game.', 'M3 9v6m3-9v12m12-12v12m3-9v6M6 12h12'],
  workshop: [
    'Playbook lab',
    'Swap one card for another of its type.',
    'M4 4h13v16H4zM7 15q0-7 7-7m-3-2 3 2-1 4M20 6v12',
  ],
}
export const leg = (r) => 6 * r.act + r.round
export const visit = (r) => r.journal?.[leg(r)]
export function choices(r, round = r.round) {
  const pair = maps[r.act].forks[round]
  // Preserve an older save's committed branch when the fork has changed.
  const committed = r.journal?.[6 * r.act + round]?.id || (round === r.round && r.pending)
  return committed && !pair.includes(committed) ? pair.map((k) => k === 'locker' ? committed : k) : pair
}
export function gainTendency(r) {
  const available = Object.keys(catalog.tendencies).filter((id) => !r.tendencies.includes(id))
  if (!available.length) return
  const roll = Math.imul(r.seed ^ Math.imul(leg(r) + 1, 7919), 0x9e3779b1) >>> 0
  const id = available[Math.floor((roll / 4294967296) * available.length)]
  r.tendencies.push(id)
  return id
}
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
  if (
    (r.pending && r.pending !== id) ||
    r.reward ||
    r.event ||
    r.outcome ||
    visit(r) ||
    !choices(r).includes(id)
  )
    return false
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
  } else if (id === 'locker') {
    record.earned = gainTendency(r)
    prep = { extra: 1 }
    record.note = (record.earned ? catalog.tendencies[record.earned].name + ' · ' : '') + 'Six opening cards'
  } else if (id === 'draw') {
    prep = { extra: 2 }
    record.note = 'Seven opening cards · Next game'
  } else if (id === 'workout') {
    prep = { boost: 5 }
    record.note = 'Team +5 OVR · Next game'
  } else return false
  delete r.pending
  r.prep = prep
  r.journal ??= {}
  r.journal[leg(r)] = record
  return true
}
export const startRound = (r) => r.bracketStart ?? 2
export function fixture(r, i = r.round) {
  if (i < startRound(r)) return 'Conference game ' + (i + 1)
  return ['Round of 64', 'Round of 32', 'Round of 16', 'Quarterfinal', 'Semifinal', 'Final'][i]
}
