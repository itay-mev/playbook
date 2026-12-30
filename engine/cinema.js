let snapshot
export function setPhotographer(fn) {
  snapshot = fn
}
export function coachPortrait(id, full = false) {
  if (!snapshot) return ''
  return `<img class="${full ? 'figure' : 'portrait'}" alt="" src="${snapshot(id, null, full)}">`
}
export function portrait(p, kit) {
  if (!snapshot) return ''
  return `<img class="headshot" alt="" src="${snapshot(p.look, kit)}">`
}
import { identity, homeTeam, badge } from './teams.js'
import { freeThrow, passProtection, contest, baseShot, rebound } from './ratings.js'

function report(p, i) {
  const pct = (n) => (n * 100).toFixed(1) + '%'
  const rows = [
    ['At rim', pct(baseShot(p, 1, false))],
    ['Mid-range', pct(baseShot(p, 5, false))],
    ['Three-point', pct(baseShot(p, 7, true))],
    ['Free throw', pct(freeThrow(p))],
    ['Rebounding', rebound(p).toFixed(2)],
  ]
  if (passProtection(p)) rows.push(['Pass steal risk', '−' + (100 * passProtection(p)).toFixed(1) + ' pp'])
  if (contest(p)) rows.push(['Nearby shot chance', '−' + (100 * contest(p)).toFixed(1) + ' pp'])
  return `<aside class="scout scout${i}" id="scout${i}"><strong>${p.name}</strong><small class="micro">Base ratings</small>
 ${rows.map(([k, v]) => '<div>' + k + '<b>' + v + '</b></div>').join('')}</aside>`
}
export function jersey(p, kit = identity()) {
  return `<svg class="jersey" viewBox="0 0 120 130" aria-hidden="true"><path fill="#102941" stroke="${kit.ink}" stroke-width="3" d="M40 7Q60 22 80 7L101 14Q91 46 110 52L107 121Q60 130 13 121L10 52Q29 46 19 14Z"/>
<path fill="${kit.hex}" d="M40 10Q60 48 80 10L96 15Q83 45 106 54L102 116Q60 125 18 116L14 54Q37 45 24 15Z"/>
<path d="M15 71L83 118H25ZM103 55L40 119H97Z" fill="#0002"/>
<path d="M37 11Q60 51 83 11M18 112Q60 118 102 112" stroke="${kit.ink}" stroke-width="3" fill="none"/>
<text text-anchor="middle" fill="${kit.ink}" x="60" y="56" font-size="${kit.name.length > 6 ? 15 : 19}">${kit.name.toUpperCase()}</text>
<text text-anchor="middle" fill="${kit.ink}" x="60" y="100" font-size="52">${p.n}</text></svg>`
}
export function draft(r, pair, b) {
  const kit = homeTeam(r)
  const picks = Array.from({ length: 7 }, (_, i) => {
    const p = r.roster[i]
    return `<div class="locker ${p ? 'filled' : ''}">${p ? portrait(p, kit) + jersey(p, kit) + '<b>' + p.name.split(' ').at(-1) + '</b>' : '<strong>' + (['PG', 'SG', 'SF', 'PF', 'C'][i] || 'BENCH') + '</strong>'}</div>`
  })
  return (
    '<div class="choices prospects">' +
    pair
      .map((p, i) =>
        b(
          'draft-' + i,
          portrait(p, kit) +
            jersey(p, kit) +
            '<small class="micro">' +
            p.role +
            ' &nbsp; / &nbsp; ' +
            p.skill +
            ' OVR</small><strong>' +
            p.name +
            '</strong>' +
            p.specialty +
            ' · ' +
            Math.round(p.height * 100) +
            ' cm',
          'panel',
        ),
      )
      .join('') +
    '</div>' +
    pair
      .map((p, i) => '<div aria-hidden="true" class="playerzone zone' + i + '"></div>' + report(p, i))
      .join('') +
    '<div class="lockers">' +
    picks.join('') +
    '</div>'
  )
}
export function flyJersey(origin, slot) {
  if (!origin || !slot || matchMedia('(prefers-reduced-motion: reduce)').matches) return
  const dest = slot.getBoundingClientRect()
  slot.animate(
    [
      {
        transform: `translate(${origin.left - dest.left}px,${origin.top - dest.top}px) scale(${origin.width / dest.width}) rotate(-12deg)`,
      },
      { transform: 'translate(0,0) scale(1)' },
    ],
    { duration: 465, easing: 'cubic-bezier(.15,.72,.27,1)' },
  )
}

// Short interstitials never own game state. Any input can cut straight to the next screen.
export function thumbnail(id) {
  return '<div class="art" data-art="' + id + '" aria-hidden="true"></div>'
}
export function interlude(heading, subtitle, team, opponent = '', kit = identity()) {
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return
  document.querySelector('.walkon')?.remove()
  const intro = document.createElement('div')
  intro.className = 'walkon'
  intro.setAttribute('aria-hidden', 'true')
  intro.innerHTML =
    '<div class="intro"><div class="micro">' +
    subtitle +
    '</div><div class="lineup">' +
    team
      .map(
        (p, i) =>
          '<div style="--i:' +
          i +
          '">' +
          portrait(p, kit) +
          jersey(p, kit) +
          '<b>' +
          p.name.split(' ').at(-1) +
          '</b></div>',
      )
      .join('') +
    '</div><strong>' +
    heading +
    '</strong>' +
    (opponent ? '<i>VS</i><strong>' + opponent + '</strong>' : '') +
    '</div>'
  document.body.append(intro)
  intro.onanimationend = (e) => {
    if (e.target === intro) intro.remove()
  }
}
export function timeoutBanner(g, report = '') {
  const caller = g.kits[g.awayTimeout ? 1 : 0]
  return '<div class="huddle timeout" style="--team:' + caller.hex + '">' +
    '<strong>' + badge(caller) + 'Timeout ' + caller.name + '</strong>' + report + '</div>'
}
export function victory(g) {
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return
  const [home, away] = g.kits
  document.querySelector('.walkon')?.remove()
  const banner = document.createElement('div')
  banner.className = 'walkon victory'
  banner.style.setProperty('--home', home.hex)
  banner.innerHTML = confetti() + '<div><strong>Victory</strong><div class="finalscore">' +
    badge(home) + home.name + '<b>' + g.score.join(' – ') + '</b>' + away.name + badge(away) + '</div></div>'
  document.body.append(banner)
  banner.onanimationend = (e) => {
    if (e.target === banner) banner.remove()
  }
}
export function confetti() {
  return (
    '<div class="confetti">' +
    Array.from(
      { length: 45 },
      (_, i) =>
        '<i style="left:' + ((i * 61) % 100) + '%;animation-delay:' + ((i * 43) % 85) / 100 + 's"></i>',
    ).join('') +
    '</div>'
  )
}
