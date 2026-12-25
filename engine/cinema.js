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

// Joint rotations share the same release time as the ball and net.
export function gym(p, shots) {
  const made = shots.filter(Boolean).length
  const marks = shots
    .map(
      (hit, i) =>
        `<span style="--delay:${i * 1.32 + 0.93}s" class="${hit ? 'hit' : 'miss'}">${hit ? '✓' : '×'}</span>`,
    )
    .join('')
  const balls = shots
    .map((hit, i) => {
      const positions = ['221 163', '231 126']
      for (let j = 1; j <= 12; j++) {
        const t = j / 12
        positions.push([231 + t * (hit ? 372 : 354), 126 - 29 * t - 4 * 81 * t * (1 - t)].join(' '))
      }
      positions.push(...(hit ? ['608 142', '610 202', '593 173'] : ['545 73', '512 104', '465 202']))
      return `<g class="shotball" opacity="0"><set attributeName="opacity" to="1" begin="${i * 1.32}s" dur="1.31s"/>
    <animateTransform attributeName="transform" type="translate" begin="${i * 1.32}s" dur="1.31s" values="${positions.join(';')}" keyTimes="0;.24;${Array.from({ length: 12 }, (_, j) => (0.28 + 0.04 * j).toFixed(2)).join(';')};.81;.93;1"/>
    <circle r="10" fill="#ff904c" stroke="#2f1a20"/><path d="M-10 0H10M0-10Q9 0 0 10M-5-8Q1 1-6 8" stroke="#713521" fill="none"><animateTransform attributeName="transform" type="rotate" from="0" to="-720" dur="1.31s" begin="${i * 1.32}s"/></path></g>`
    })
    .join('')
  return `<div class="trial">
 <div class="micro">${p.name} &nbsp; / &nbsp; #${p.n} &nbsp; / &nbsp; ${p.specialty} &nbsp; / &nbsp; ${p.skill} OVR</div>
 <svg class="gym" viewBox="0 0 800 244">
 <defs><linearGradient id="wall" x2="0" y2="1"><stop stop-color="#192634"/><stop offset="1" stop-color="#345674"/></linearGradient><linearGradient id="wood" x2="0" y2="1"><stop stop-color="#c69062"/><stop offset="1" stop-color="#936e57"/></linearGradient></defs>
 <rect width="800" height="244" fill="url(#wall)"/><path d="M0 90H800M0 107H800" stroke="#bfe7df" opacity=".2" stroke-width="9"/>
 ${Array.from({ length: 8 }, (_, i) => `<g transform="translate(${i * 108} 0)"><path d="M19 0V188" stroke="#162838" stroke-width="9"/><path d="M24 18h85" stroke="#e2fffc" stroke-width="5"/><path d="M24 21H109L160 189H-28Z" fill="#f5fffa" opacity=".05"/></g>`).join('')}
 <rect y="185" width="800" height="62" fill="url(#wood)"/><path d="M305 196H800V234H305Z" fill="#137f84"/><path d="M800 196H305Q215 215 305 234H800M305 196V234M51 185L-50 244" stroke="#fff4db" fill="none"/>
 <path d="M635 84L718 132V213" fill="none" stroke="#0c2237" stroke-width="11"/><rect x="697" y="149" width="48" height="66" rx="5" fill="#182d47"/><path d="M628 43V105" stroke="white" stroke-width="6"/>
 <path d="M586 97L596 123H615L625 97M592 97L611 123M619 97L600 123M592 110H620" stroke="#fffbeb" stroke-width="1.4" fill="none">
 ${shots.map((hit, i) => (hit ? `<animateTransform attributeName="transform" type="translate" values="0 0;2 5;0 0" dur=".22s" begin="${i * 1.32 + 0.94}s"/>` : '')).join('')}</path>
 <path d="M585 97H631" stroke="#ff6036" stroke-width="5"/>
 <ellipse cx="197" cy="215" rx="39" ry="5" fill="#512e29" opacity=".5"/>
 <g stroke-linecap="round" stroke-linejoin="round">
 <path d="M180 212L199 191 187 175M205 212L215 193 197 175" fill="none" stroke="#ab7053" stroke-width="10"><animate attributeName="d" values="M180 212L199 191 187 175M205 212L215 193 197 175;M180 212L190 187 187 166M205 212L202 187 197 166;M180 212L199 191 187 175M205 212L215 193 197 175" keyTimes="0;.24;1" dur="1.32s" repeatCount="5"/></path>
 <path d="M177 213H190M202 213H215" stroke="#fff" stroke-width="7"/>
 <g><animateTransform attributeName="transform" type="translate" values="0 0;0 -9;0 -9;0 0" keyTimes="0;.24;.51;1" dur="1.32s" repeatCount="5"/>
 <path d="M187 173L182 185M195 173L204 185" stroke="#093e52" stroke-width="14"/>
 <path d="M192 174L198 147" stroke="#19c6ac" stroke-width="23"/><circle cx="201" cy="131" r="11" fill="#bd805e"/><path d="M192 134Q189 116 208 124" fill="#19212b" stroke="#19212b" stroke-width="7"/>
 <text fill="#092e44" font-size="16" x="187" y="166">${p.n}</text>
 <path d="M202 150L210 166 220 163" stroke="#bd805e" fill="none" stroke-width="8"><animate attributeName="d" values="M202 150L210 166 220 163;M202 150L219 146 229 132;M202 150L219 141 236 133;M202 150L219 141 236 133;M202 150L210 166 220 163" keyTimes="0;.22;.29;.55;1" dur="1.32s" repeatCount="5"/></path>
 </g></g>${balls}</svg>
 <div class="row tally">${marks}<strong>${made} / 5</strong></div></div>`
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
