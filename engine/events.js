import { badge, homeTeam } from './teams.js'
import { portrait } from './cinema.js'
import { stops, trial, icon } from './journey.js'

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
  const progress = team ? '<strong class="exercise">High knees</strong>'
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
    const stage = t >= 7 ? 'Complete' : t >= 3.24 ? 'Squat jumps' : 'High knees'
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
