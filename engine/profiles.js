import { catalog } from './game.js'
import { cardChallenges } from './cards.js'

export const starter = 'ike_joel'
export const coaches = {
  ike_joel: {
    effect: 'Better open threes. The bonus doubles after a missed three.',
  },
  jozef_seweryn: {
    effect: 'Rebound better with each consecutive team rebound.',
    challenge: 'Win a campaign game with 10 team rebounds.',
    met: (g) => g.players.reduce((sum, p) => sum + (p.team ? 0 : p.boards), 0) >= 10,
  },
  terance_caelan: {
    effect: 'Force tougher shots in a zone defense.',
    challenge: 'Win a campaign game with a zone installed.',
    met: (g) => catalog.cards[g.d]?.tags.includes('zone'),
  },
  harley_ramsey: {
    effect: 'Force tougher shots when playing a press.',
    challenge: 'Win a campaign game with a press installed.',
    met: (g) => catalog.cards[g.d]?.tags.includes('press'),
  },
  kyro_austin: {
    effect: 'Give your ball handler a shooting boost off screens.',
    challenge: 'Win the Island Invitational.',
    met: (_, r) => r.act === 0 && r.round === 5,
  },
}

export const profileIds = [0, 1, 2]
export const modifiers = {
  exchanges: 'One exchange per stoppage',
  timeouts: 'Two timeouts per half',
}
export const specialties = {
  Shooter: 'More accurate from beyond the arc.',
  Playmaker: 'Passes are harder to intercept.',
  Stopper: 'Reduces nearby opponents’ shot accuracy.',
  Rebounder: 'Stronger in rebound contests.',
  Slasher: 'Finishes better near the rim.',
  'Stretch Big': 'Combines outside shooting and rebounding.',
  'Two-Way Wing': 'Contests shots and finishes at the rim.',
  'Floor General': 'Protects passes and shoots well from mid-range.',
}
export const playerChallenges = {
  'Stretch Big': ['Win with five team threes.', 'three', 5, ['PF', 'C']],
  'Two-Way Wing': ['Win with three team steals.', 'steals', 3, ['SG', 'SF']],
  'Floor General': ['Win with eight team assists.', 'assists', 8, ['PG', 'SG']],
}
export function recruitType(role, original, available, roll) {
  const options = (available || []).filter((key) => playerChallenges[key]?.[3].includes(role))
  if (!options.length || roll >= 0.25) return original
  return options[Math.floor(roll * 4 * options.length)]
}

function career() {
  return {
    wins: 0, losses: 0, trophies: 0, conference: 0, streak: 0, comeback: 0, scorer: null,
    coaches: {}, calls: {}, champions: [],
  }
}
function recordResult(stats, r, m, streak) {
  const coach = stats.coaches[r.coach] ??= { wins: 0, losses: 0, trophies: 0, titles: 0 }
  if (m.home <= m.away) {
    stats.losses++
    coach.losses++
    return
  }
  stats.wins++
  coach.wins++
  if (!r.tour) stats.streak = Math.max(stats.streak, streak)
  if (m.round !== 5) return
  stats.trophies++
  coach.trophies++
  if (m.act === 1) stats.conference++
  if (m.act === 2) {
    coach.titles++
    stats.champions.push({
      coach: r.coach, brand: r.brand, tour: !!r.tour, alternate: !!r.alternate,
      modifiers: r.modifiers || [], losses: r.results.filter((g) => g.home < g.away).length,
      deck: r.deck.slice(), tendencies: r.tendencies.slice(),
      roster: r.roster.map(({ name, role, n, skill, specialty, look }, i) => ({
        name, role, n, skill, specialty, look: look ?? (i < 5 ? i : i + 5),
      })),
      opponent: m.opponent, home: m.home, away: m.away,
    })
  }
}
export function mastered(profile, id) {
  return !!profile.career.coaches[id]?.titles
}
export const selectedKey = 'playbook.activeProfile'
export const profileKey = (id) => 'playbook.profile.v1.' + id
export function selectedProfile() {
  try {
    const id = Number(localStorage.getItem(selectedKey))
    if (profileIds.includes(id)) return id
  } catch {}
  return 0
}
export function loadProfile(id, run) {
  let saved
  try {
    saved = JSON.parse(localStorage.getItem(profileKey(id)))
  } catch {}
  // Before profiles, a season index was the only local identity.
  const inherited = Array.isArray(saved?.coaches) ? saved.coaches : [run?.coach]
  const unlocked = Object.keys(coaches).filter((key) => key === starter || inherited.includes(key))
  const profile = { cards: [], archetypes: [], career: career(), ...saved, id, coaches: unlocked }
  // Older runs have scores and tournament results, but no individual box scores.
  if (!saved?.career && run?.coach) {
    run.results.forEach((m, i) => recordResult(profile.career, run, m, i + 1))
    if (run.outcome) profile.cards = Object.keys(cardChallenges).filter((k) => cardChallenges[k][1](profile.career))
  }
  return profile
}
export function recordGame(profile, game, run, result) {
  const stats = profile.career
  recordResult(stats, run, result, run.results.length)
  for (const [id, n] of Object.entries(game.calls)) stats.calls[id] = (stats.calls[id] || 0) + n
  const players = game.players.filter((p) => !p.team)
  for (const p of players) {
    if (p.pts > (stats.scorer?.points || 0)) stats.scorer = { name: p.name, points: p.pts }
  }
  if (result.home <= result.away) return
  stats.comeback = Math.max(stats.comeback, game.maxDeficit)
  // Keep qualifying performances with the saved run. Only a finished run changes the pool.
  const earned = run.qualified ??= { coaches: [], archetypes: [] }
  for (const [id, coach] of Object.entries(coaches)) {
    if (!profile.coaches.includes(id) && !earned.coaches.includes(id) && coach.met?.(game, run))
      earned.coaches.push(id)
  }
  for (const [type, [, stat, threshold]] of Object.entries(playerChallenges)) {
    if (profile.archetypes.includes(type) || earned.archetypes.includes(type)) continue
    if (players.reduce((n, p) => n + p.stats[stat], 0) >= threshold) earned.archetypes.push(type)
  }
}

export function finishProgression(profile, run) {
  if (!run.outcome || run.progressionComplete) return
  run.progressionComplete = true
  const stats = profile.career
  const notices = new Set(profile.pendingUnlocks)
  for (const id of run.qualified?.coaches || []) {
    if (profile.coaches.includes(id)) continue
    profile.coaches.push(id)
    notices.add('Coach · ' + catalog.coaches[id].name)
  }
  for (const [id, [, met]] of Object.entries(cardChallenges)) {
    if (profile.cards.includes(id) || !met(stats)) continue
    profile.cards.push(id)
    notices.add('Card · ' + catalog.cards[id].name)
  }
  for (const type of run.qualified?.archetypes || []) {
    if (profile.archetypes.includes(type)) continue
    profile.archetypes.push(type)
    notices.add('Player · ' + type)
  }
  if (run.outcome === 'Champions' && stats.coaches[run.coach].titles === 1) {
    notices.add('Deck · ' + catalog.coaches[run.coach].alternate.name)
    if (stats.champions.length === 1) notices.add('Challenge modifiers')
  }
  if (notices.size) profile.pendingUnlocks = [...notices]
  delete run.qualified
}

export const padlock = '<svg class="padlock" role="img" aria-label="Locked" viewBox="0 0 24 24">' +
  '<rect x="4" y="10" width="16" height="12" rx="2"/><path d="M7 10V7a5 5 0 0 1 10 0v3M12 15v3"/></svg>'

export function coachGrid(profile, selected, portrait, prefix, trophies = false) {
  return '<div class="coachgrid">' + Object.entries(coaches).map(([id, entry]) => {
    const locked = !profile.coaches.includes(id)
    const name = catalog.coaches[id].name
    const action = locked ? 'aria-disabled="true"' : 'data-do="' + prefix + id + '"'
    const hint = locked ? entry.challenge : entry.effect
    const count = profile.career.coaches[id]?.trophies || 0
    const medals = trophies && !locked ? '<span class="cup"><svg viewBox="0 0 24 24"><path d="M6 3h12v6q0 6-6 7-6-1-6-7ZM6 5H2q0 7 5 7m11-7h4q0 7-5 7M12 16v5m-5 0h10"/></svg>' +
      count + '<span role="tooltip">' + count + ' tournament ' + (count === 1 ? 'trophy' : 'trophies') + ' won</span></span>' : ''
    return '<button class="coachtile" ' + action + ' aria-pressed="' + (id === selected) +
      '" aria-label="' + name + '" aria-describedby="hint-' + id + '">' + portrait(id) +
      '<strong>' + name + '</strong>' + medals +
      (locked ? padlock : '') +
      '<span id="hint-' + id + '" role="tooltip">' + hint + '</span></button>'
  }).join('') + '</div>'
}
