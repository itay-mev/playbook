export function jersey(p) {
  return `<svg class="jersey" viewBox="0 0 120 130" aria-hidden="true"><path fill="#102941" stroke="#83e6de" stroke-width="3" d="M40 7Q60 22 80 7L101 14Q91 46 110 52L107 121Q60 130 13 121L10 52Q29 46 19 14Z"/>
<path fill="#0c706f" d="M40 10Q60 48 80 10L96 15Q83 45 106 54L102 116Q60 125 18 116L14 54Q37 45 24 15Z"/>
<path d="M15 71L83 118H25ZM103 55L40 119H97Z" fill="#096061"/>
<path d="M37 11Q60 51 83 11M18 112Q60 118 102 112" stroke="#72f2df" stroke-width="3" fill="none"/>
<text text-anchor="middle" fill="#adfff2" x="60" y="56" font-size="20">T I D E</text>
<text text-anchor="middle" fill="#fff7df" x="60" y="100" font-size="52">${p.n}</text></svg>`
}
export function draft(r, pair, b) {
  const picks = Array.from({ length: 7 }, (_, i) => {
    const p = r.roster[i]
    return `<div class="locker ${p ? 'filled' : ''}">${p ? jersey(p) + '<b>' + p.name.split(' ').at(-1) + '</b>' : '<strong>' + (['PG', 'SG', 'SF', 'PF', 'C'][i] || 'BENCH') + '</strong>'}</div>`
  })
  return (
    '<div class="choices prospects">' +
    pair
      .map((p, i) =>
        b(
          'draft-' + i,
          jersey(p) +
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
    '</div><div class="lockers">' +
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
export function interlude(heading, subtitle, team, opponent = '') {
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
        (p, i) => '<div style="--i:' + i + '">' + jersey(p) + '<b>' + p.name.split(' ').at(-1) + '</b></div>',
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
