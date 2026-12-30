import { badge, homeTeam } from './teams.js'
import { portrait } from './cinema.js'
import { stops, trial, icon } from './journey.js'
import { catalog } from './game.js'

const reveals = {
  'Rolled ankle': ['#ff8067', 'M8 3h8v4h5v9h-5v5H8v-5H3V7h5zM12 9v5m-2-3h4'],
  'Argument at practice': ['#ff8067', 'M9 3H2v11h4l3 4v-4m6-9h7v12h-4l-3 4v-4M13 2l-3 7h4l-3 7'],
  'Breakout practice': ['#86ecc8', 'M3 20l7-7 3 3 8-10m-7 0h7v7M6 2v6M3 5h6'],
  'Alumni clinic': ['#86ecc8', 'M2 8l10-5 10 5-10 5zM6 11v6q6 5 12 0v-6M22 8v9'],
  'National spotlight': ['#ffc56f', 'M3 4h9l3 6-7 3zM9 13l1 8 12-6-7-5M3 4l-1-2m11 13 5-2'],
  'Extra minutes for the star': ['#ffc56f', 'M12 2a10 10 0 1 1-10 10M12 6v6l4 3M5 2v6M2 5h6'],
}
export function eventResult(r, record, format, button) {
  const [accent, path] = reveals[record.event] || ['#ffb05b']
  const art = path ? '<svg viewBox="0 0 24 24"><path d="' + path + '"/></svg>' : icon(record.id)
  const player = r.roster.find((p) => p.id === record.subject)
  const perk = catalog.tendencies[record.earned]
  const lines = record.note.split(' · ').filter((part) => part !== record.event && part !== perk?.name)
  return '<div class="eventresult" style="--accent:' + accent + '">' +
    '<div class="eventmark">' + art + (player ? portrait(player, homeTeam(r)) : '') + '</div>' +
    lines.map((line) => '<strong>' + line + '</strong>').join('') +
    (perk ? '<div class="impact"><strong>' + perk.name + '</strong><p>' + format(perk) + '</p></div>' : '') +
    button('continue', 'Continue', 'action') + '</div>'
}

export function trainingBonuses(r) {
  const bonuses = []
  if (r.conditioning) bonuses.push('+1 Stamina')
  if (r.stripe) bonuses.push('+6 Free Throw')
  return bonuses.length ? '<div class="trainingbonuses">' + bonuses.join(' · ') + ' this act</div>' : ''
}

export function playerChoices(r, id, button) {
  const kit = homeTeam(r)
  const shooting = id === 'trial'
  const training = id === 'camp'
  const gain = id === 'spotlight' ? 10 : training ? 4 : 3
  const hint = training ? 'One player +4 OVR or team +1 OVR' : stops[id][1]
  const rows = r.roster.map((p, i) => {
    const next = Math.min(99, p.skill + gain)
    const result = shooting
      ? '<b>' + Math.round(100 * trial(r, p).chance) + '%</b><small>Per shot</small>'
      : '<b>' + p.skill + ' → ' + next + '</b><small>OVR</small>'
    return button((training ? 'train-' : 'take-') + i, portrait(p, kit) +
      '<div><strong>' + p.name + '</strong><small>#' + p.n + ' · ' + p.role + ' · ' + p.specialty +
      '</small></div><div class="gain">' + result + '</div>', 'trainee')
  }).join('')
  return '<div class="drillbrief">' + icon(training ? 'workout' : id) + hint + '</div>' +
    '<div class="trainees" style="--kit:' + kit.hex + '">' + rows + '</div>' +
    (training ? button('drill', 'Team drill', 'action teamdrill') : '')
}

export function practiceScreen(r, { title, player, shots, team, prospect, record }, button) {
  const kit = homeTeam(r)
  const name = team ? kit.name : '#' + player.n + ' ' + player.name
  const medal = team ? badge(kit) : portrait(player, kit)
  const progress = team ? '<strong class="exercise">Warm-up</strong>'
    : '<div class="tally">' + shots.map(() => '<span></span>').join('') + '</div>'
  const outcome = team ? '+1 Stamina this act' : prospect ? shots.filter(Boolean).length + ' / 5'
    : record.gain == null ? record.note : '+' + record.gain + ' OVR this season'
  return '<div class="filmhead">' + medal + '<div><small>' + title + '</small><strong>' + name +
    '</strong></div></div><div class="filmfoot">' + progress +
    '<strong class="verdict" hidden>' + outcome + '</strong>' +
    button(prospect ? 'hub' : 'continue', 'Next', 'action') +
    '<div class="drillmeter"></div></div>'
}

// Use the arena clock for the score strip so pausing never reveals a future shot.
export function practiceOverlay(view, sound) {
  const team = !!view.conditioning
  const duration = team ? 7 : 10.5
  const t = view.time
  const bar = view.bar ??= document.querySelector('.filmfoot')
  bar.style.setProperty('--progress', Math.min(1, t / duration))
  if (team) {
    const stage = t >= 7 ? 'Complete' : t >= 6.05 ? 'Cool down' : t >= 2.25 ? 'Sprint' : 'Warm-up'
    if (view.exercise !== stage) {
      view.exercise = stage
      bar.querySelector('.exercise').textContent = stage
    }
  } else {
    view.scored ??= 0
    while (view.scored < view.shots.length && t >= view.scored * 2.1 + 1.37) {
      const index = view.scored++
      const made = view.shots[index]
      const mark = bar.querySelector('.tally').children[index]
      mark.className = made ? 'hit' : 'miss'
      mark.textContent = made ? '✓' : '×'
      if (t < duration) sound(made ? 'net' : 'rim')
    }
  }
  bar.querySelector('.verdict').hidden = team ? t < duration : view.scored < 5
  view.finished = t >= duration
}
