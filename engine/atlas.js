import { maps, visit, stops } from './journey.js'
const series = (n, fn) => Array.from({ length: n }, (_, i) => fn(i)).join('')
const views = [
  ['#204568', '#e99068', '#ffdd94', '#173855'],
  ['#174f70', '#92d2c3', '#fff3bc', '#164652'],
  ['#231949', '#b36a9e', '#ffc6ae', '#262041'],
]
function panorama(act) {
  const [sky, low, sun, shade] = views[act]
  const x = [775, 285, 624][act]
  let art = `<defs>
    <linearGradient id="sky" x2="0" y2="1"><stop stop-color="${sky}"/><stop offset="1" stop-color="${low}"/></linearGradient>
    <radialGradient id="dawn"><stop stop-color="${sun}" stop-opacity=".52"/><stop offset="1" stop-color="${sun}" stop-opacity="0"/></radialGradient>
    <linearGradient id="depth" x2="0" y2="1"><stop stop-color="#041526" stop-opacity="0"/><stop offset="1" stop-color="#051423" stop-opacity=".84"/></linearGradient>
    <pattern id="windows" patternUnits="userSpaceOnUse" width="17" height="34"><path stroke="#fece91" stroke-width="3" d="M0 5h5m5 0h4M2 13h4m6 9h3M1 30h5"/></pattern>
  </defs><rect width="1080" height="300" fill="url(#sky)"/>
  <circle cx="${x}" cy="109" r="185" fill="url(#dawn)"/><circle cx="${x}" cy="109" r="51" fill="${sun}"/>
  ${series(37, (i) => `<circle cx="${(i * 67) % 1080}" cy="${(i * 31) % 97}" r="${(i % 3) * 0.44 + 0.45}" fill="white" opacity=".6"/>`)}
  <g class="wind">${series(18, (i) => `<path d="M${(91 * i) % 1080} ${40 + ((i * 37) % 120)}h${26 + ((i * 41) % 126)}" stroke="white" stroke-width="${(i % 5) + 1}" opacity=".15"/>`)}</g>`
  if (act === 0) {
    art += `<path fill="#735474" d="M0 124L85 91 210 136 355 115 426 142 514 121 642 151 825 148 990 98 1080 129V204H0Z"/>
    <path fill="#244462" d="M0 144L173 162 290 143 422 163 542 138 687 172 755 185 935 144 1013 139 1080 118V220H0Z"/>
    <rect y="181" width="1080" height="119" fill="#286385"/>
    ${series(53, (i) => `<path stroke="${sun}" opacity=".55" stroke-width="2" d="M${x - 70 + ((13 * i) % 125)} ${183 + i * 2}h${10 + (i % 37)}"/>`)}
    ${series(45, (i) => `<path stroke="#85f4ed" opacity=".45" stroke-width="2" d="M${(i * 173) % 1080} ${184 + ((i * 29) % 115)}h${10 + (i % 37)}"/>`)}
    <g transform="translate(184,53)"><path fill="#fff0cf" d="M-8 21H9L19 115H-19Z"/><path fill="#cf5743" d="M-11 39H11L13 60H-13ZM-15 79H15L17 95H-17Z"/><path d="M-12 22V4L0-5 12 4V22Z" fill="#12263e"/><path fill="#ffe0a2" d="M-6 8H6V17H-6Z"/><path fill="#ffe6a1" opacity=".32" d="M6 8L237-42V15L6 16Z"/></g>
    <path fill="${shade}" d="M0 124L48 170 152 163 200 152 318 198H0ZM1080 165L874 198 818 223 1080 245Z"/>
    <g class="sail" transform="translate(527,191)"><path fill="white" d="M0-44V0H-28ZM4-34V0H21Z"/><path fill="${shade}" d="M-34 3H28L19 13H-26Z"/></g>`
  } else if (act === 1) {
    art +=
      series(10, (i) => {
        const h = 16 + ((i * 43) % 116)
        return `<g transform="translate(${i * 120 - 18},${h})"><path fill="${i % 2 ? '#41688a' : '#587a92'}" d="M-201 264L0 0 192 263Z"/><path fill="#dff7f3" d="M-53 70L0 0 53 73 19 56 10 68 -11 40Z"/><path fill="#144363" opacity=".46" d="M0 0L192 263H-7L12 100 -14 70Z"/></g>`
      }) + `<path fill="#236574" d="M0 138L257 217 468 140 680 200 993 128 1080 157V300H0Z"/>`
    art += series(
      100,
      (i) =>
        `<path fill="${shade}" transform="translate(${i * 11},${158 + ((i * 23) % 50) + 39 * Math.sin(i / 8)})" d="M0 0L-18 35H-9L-24 62H-16L-34 98V166H34V98L16 62H24L9 35H18Z"/>`,
    )
  } else {
    for (let j = 0; j < 2; j++)
      art += series(29, (i) => {
        const y = 52 + j * 65 + (((i + 23 * j) * 71) % 127)
        return `<g transform="translate(${i * 39 - 12 + j * 13},${y})"><path d="M0 250V0H8V-9H16V-23H19V-9H33V0H43V250Z" fill="${j ? shade : '#564777'}"/><rect x="4" y="6" width="34" height="190" fill="url(#windows)" opacity=".6"/><path stroke="#ffaf86" stroke-width="3" d="M3 0h36"/></g>`
      })
    art += `<path fill="#201e37" d="M0 223H1080V300H0Z"/><path d="M0 230H1080M0 239H1080" stroke="#e88fb9" stroke-width="2"/><path class="train" stroke-width="4" stroke="#fff1d4" d="M0 234h166"/>`
  }
  return art + '<rect width="1080" height="300" fill="url(#depth)"/>'
}
const court = 'M-13-9H13V9H-13ZM0-9V9M-13-4Q-5 0-13 4M13-4Q5 0 13 4'
const cup = 'M-8-10H8V-2Q8 6 0 6Q-8 6-8-2ZM0 6V11M-6 11H6M8-7H13Q13 1 8 1M-8-7H-13Q-13 1-8 1'
export function atlas(r, fixtures, travel) {
  const map = maps[r.act]
  let roads = '',
    nodes = '',
    motion = ''
  let prev = [-16, map.heights[0]]
  map.forks.forEach((pair, i) => {
    const x = 160 + i * 175,
      y = map.heights[i],
      past = i < r.round,
      now = i === r.round
    const taken = r.journal?.[6 * r.act + i]?.id
    for (const [j, id] of pair.entries()) {
      const fx = x - 100,
        fy = Math.max(42, Math.min(228, (prev[1] + y) / 2 + (j ? 66 : -66)))
      const left = `M${prev.join(' ')} C${prev[0] + 40} ${prev[1]} ${fx - 38} ${fy} ${fx} ${fy}`
      const right = ` C${fx + 44} ${fy} ${x - 47} ${y} ${x} ${y}`
      const live = now && !taken,
        done = id === taken
      const color = done ? '#45f8cf' : live ? '#ffdfa1' : '#c3d4ec'
      roads += `<path d="${left + right}" fill="none" stroke="#06162b" stroke-width="8" opacity=".53"/><path d="${left + right}" fill="none" stroke="${color}" stroke-width="3.5" opacity="${done || live ? 1 : 0.53}" stroke-dasharray="${done ? 'none' : '5 7'}"/>`
      if (now && done && travel)
        motion = `<g class="travel"><animateMotion dur=".95s" fill="freeze" path="${left + right}"/><g transform="translate(-23,-34)"><rect width="46" height="22" rx="5" fill="#ffcf7f"/><path stroke="#1a3243" stroke-width="8" stroke-dasharray="7 2" d="M3 9h42"/><circle cx="10" cy="22" r="5" fill="#132038"/><circle cx="36" cy="22" r="5" fill="#132038"/></g></g>`
      nodes += `<g class="fork ${live ? 'live' : ''}" ${live ? `role="button" tabindex="0" data-do="season:stop-${id}" aria-label="${stops[id][0]}"` : ''} transform="translate(${fx},${fy})"><title>${stops[id][0]} · ${stops[id][1]}</title>
     <circle r="${live ? 24 : 19}" fill="#10233b" stroke="${color}" stroke-width="${live || done ? 3 : 1.6}"/><path d="${stops[id][2]}" transform="translate(-12,-12)" fill="none" stroke="${color}" stroke-width="2.2"/></g>`
    }
    const color = past ? '#42eed2' : now ? '#ffdc94' : '#ccd9e1'
    if (now)
      nodes += `<circle class="pulse" cx="${x}" cy="${y}" r="31" stroke="${color}" stroke-width="3" fill="none"/>`
    nodes += `<g transform="translate(${x},${y})"><circle r="25" fill="#092033" stroke="${color}" stroke-width="3"/><path d="${past ? 'M-10 0l7 7 14-15' : i === 5 ? cup : court}" stroke="${color}" fill="none" stroke-width="2.5"/></g>
    <rect x="${x - 69}" y="256" width="138" height="32" rx="8" fill="${now ? color : '#0c1b2d'}"/>
    <text text-anchor="middle" x="${x}" y="279" font-size="21" fill="${now ? '#0d2033' : color}">${fixtures[i].toUpperCase()}</text>`
    prev = [x, y]
  })
  return `<svg class="atlas" viewBox="0 0 1080 300" aria-label="${map.name}">${panorama(r.act) + roads + nodes + motion}</svg>`
}
