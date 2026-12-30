import { catalog } from './game.js'
import { cardAvailable } from './cards.js'

export const maps = [
  { name: 'Island Invitational', start: 3 },
  { name: 'Conference Championship', start: 2 },
  { name: 'National Championship', start: 0 },
]

// Keep the route independent of bracket draws, game results and menu previews.
export function eventRoute(seed, act) {
  let state = Math.imul(seed ^ (act + 1) * 7919, 0x9e3779b1) >>> 0
  const roll = (n) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    return Math.floor(state / 4294967296 * n)
  }
  function shuffle(items) {
    for (let i = items.length - 1; i > 0; i--) {
      const j = roll(i + 1)
      const temp = items[i]
      items[i] = items[j]
      items[j] = temp
    }
    return items
  }
  const events = shuffle(['workshop', 'locker', 'mystery', 'trial', 'clinic'])
  events.splice(roll(3), 0, 'conditioning')
  const specials = shuffle(['stripe', 'bench', 'spotlight']).slice(0, 2)
  // Spread the two special events across the act, leaving time to use a training bonus.
  const others = specials.flatMap((id) => {
    const pair = shuffle(['draw', 'workout'])
    pair.splice(roll(2), 0, id)
    return pair
  })
  // One standalone chance to trim the deck, keeping at least one of each core stop.
  const slot = roll(2) ? 'draw' : 'workout'
  others[roll(2) ? others.indexOf(slot) : others.lastIndexOf(slot)] = 'remove'
  return events.map((id, i) => roll(2) ? [id, others[i]] : [others[i], id])
}
export const stops = {
  remove: ['Trim the playbook', 'Remove one card from your deck.', 'M5 3h14v18H5zM9 12h6'],
  mystery: ['Mystery event', 'Choose this stop to reveal what happens.', 'M8 8a4 4 0 1 1 6 3.5Q12 13 12 15M12 19v1'],
  locker: ['Team dinner', 'Gain a random permanent Tendency, good or bad. Draw one extra card next game.',
    'M3 3v5q0 3 3 3t3-3V3M6 3v18M20 3q-6 2-6 10h6M20 3v18'],
  clinic: ['Skills clinic', '+3 OVR for one player this season.', 'M5 4h14v16H5zM8 8h8m-4 3v6m-3-3h6'],
  conditioning: ['Conditioning', 'Team +1 Stamina for the rest of this act.',
    'M2 16a4 4 0 1 1 8 0 4 4 0 1 1-8 0m12 0a4 4 0 1 1 8 0 4 4 0 1 1-8 0M6 16l4-8h6l-5 8H6m12 0-3-12h3M7 5h4'],
  stripe: ['Free throw clinic', 'Team +6 Free Throw for the rest of this act.',
    'M3 4h18v9h-4M7 13H3V4M6 10h12m-11 0 2 9h6l2-9m-9 4h8M12 10v9'],
  bench: ['Second unit', 'All current reserves gain 3 OVR this season.',
    'M4 5h16v6H4zM2 14h20v3H2zM6 17v3m12-3v3M7 11v3m10-3v3'],
  spotlight: ['Spotlight', 'One player gains 10 OVR next game.',
    'M12 2l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1z'],
  // A partially resolved Film room can still be completed on an older save.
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
  const pair = (r.route || eventRoute(r.seed, r.act))[round]
  // Preserve an older save's committed branch when the fork has changed.
  const committed = r.journal?.[6 * r.act + round]?.id || (round === r.round && r.pending)
  return committed && !pair.includes(committed)
    ? [committed, pair[1]]
    : pair
}
const titleRewards = ['steady_nerves', 'glue', 'game_time', 'winning_culture']
export function gainTendency(r, title = false) {
  const available = (title ? titleRewards : Object.keys(catalog.tendencies)).filter((id) => !r.tendencies.includes(id))
  if (!available.length) return
  const roll = Math.imul(r.seed ^ Math.imul(leg(r) + 1, 7919), 0x9e3779b1) >>> 0
  const id = available[Math.floor((roll / 4294967296) * available.length)]
  r.tendencies.push(id)
  return id
}
export const icon = (id) => '<svg viewBox="0 0 24 24"><path d="' + stops[id][2] + '"/></svg>'

const surprises = [
  { name: 'Trim the playbook', remove: true },
  { name: 'Rolled ankle', injury: true },
  { name: 'Argument at practice', tendency: 'locker_room_issues' },
  { name: 'Breakout practice', skill: 4 },
  { name: 'Alumni clinic', team: true },
  { name: 'National spotlight', skill: 6, tendency: 'stage_fright' },
  { name: 'Extra minutes for the star', skill: 6, tendency: 'locker_room_issues' },
]
function surprise(r) {
  const previous = Object.values(r.journal || {}).map((stop) => stop.event)
  const starters = r.roster.slice(0, 5)
  const improving = starters.filter((p) => p.skill < 99)
  const choices = surprises.filter((e) => (!e.remove || r.deck?.length > 1) && (!e.skill || improving.length) && !r.tendencies.includes(e.tendency))
  const options = choices.filter((e) => !previous.includes(e.name))
  const roll = Math.imul(r.seed ^ Math.imul(leg(r) + 1, 4933), 0x9e3779b1) >>> 0
  const event = options[Math.floor(roll / 4294967296 * options.length)] ?? choices[roll % choices.length]
  const pool = event.skill ? improving : starters
  const player = pool[roll % pool.length]
  return { event, player }
}
export function removalStop(r, id) {
  return id === 'remove' || (id === 'mystery' && !!surprise(r).event.remove)
}
function mystery(r, record) {
  const { event, player } = surprise(r)
  if (event.skill || event.injury) record.subject = player.id
  record.event = event.name
  const notes = [event.name]
  if (event.injury) {
    record.note = event.name + ' · ' + player.name + ' −6 OVR next game'
    return { injury: player.id }
  }
  if (event.team) {
    for (const p of r.roster) p.skill = Math.min(99, p.skill + 1)
    notes.push('Team +1 OVR this season')
  }
  if (event.skill) {
    const amount = Math.min(99 - player.skill, event.skill)
    player.skill += amount
    notes.push(player.name + ' +' + amount + ' OVR this season')
  }
  if (event.tendency) {
    record.earned = event.tendency
    r.tendencies.push(event.tendency)
    notes.push(catalog.tendencies[event.tendency].name)
  }
  record.note = notes.join(' · ')
  return null
}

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
export function resolveStop(r, id, index, replacement, profile) {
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
  const removal = removalStop(r, id)
  let prep = null
  if (id === 'clinic' || id === 'trial') {
    const p = r.roster[index]
    if (!p) return false
    record.subject = p.id
    let amount = 3
    if (id === 'trial') {
      record.shots = trial(r, p).shots
      amount = record.shots.filter(Boolean).length >= 3 ? 4 : 1
      record.player = { ...p }
      record.replay = true
    }
    amount = Math.min(99 - p.skill, amount)
    record.gain = amount
    p.skill += amount
    record.note = p.name + ' · +' + amount + ' OVR this season'
  } else if (id === 'conditioning') {
    r.conditioning = 1
    record.note = 'Team +1 Stamina this act'
    record.replay = true
  } else if (id === 'stripe') {
    r.stripe = 6
    record.note = 'Team +6 Free Throw this act'
  } else if (id === 'bench') {
    for (const p of r.roster.slice(5)) p.skill = Math.min(99, p.skill + 3)
    record.note = 'Reserves +3 OVR this season'
  } else if (id === 'spotlight') {
    const p = r.roster[index]
    if (!p) return false
    record.subject = p.id
    prep = { spotlight: p.id }
    record.note = p.name + ' +' + Math.min(10, 99 - p.skill) + ' OVR next game'
  } else if (removal) {
    if (index !== -1 && (!Number.isInteger(index) || !r.deck[index] || r.deck.length < 2)) return false
    if (id === 'mystery') record.event = stops.remove[0]
    if (index === -1) record.note = 'Deck unchanged'
    else {
      record.removed = r.deck.splice(index, 1)[0]
      record.note = catalog.cards[record.removed].name + ' removed'
    }
  } else if (id === 'workshop') {
    const from = r.deck[index],
      to = catalog.cards[replacement]
    if (!from || !to || replacement === from || catalog.cards[from].kind !== to.kind || !cardAvailable(replacement, profile)) return false
    r.deck[index] = replacement
    record.note = catalog.cards[from].name + ' → ' + to.name + ' · Full deck'
  } else if (id === 'film') {
    if (!r.deck[index]) return false
    prep = { pin: r.deck[index] }
    record.note = catalog.cards[prep.pin].name + ' · Opening hand'
  } else if (id === 'mystery') {
    prep = mystery(r, record)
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
  if (!record.replay && !removal) record.notice = true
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
