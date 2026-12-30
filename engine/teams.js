// One vector silhouette per mascot, reused for the court, scoreboard and campaign.
export const clubs = [
  [
    'Tide',
    'M1 30C15 27 9 3 30 5Q38 6 36 16Q29 9 25 16Q23 26 41 24Q31 36 18 31Q10 37 1 30M8 26Q17 24 22 10Q14 22 8 26',
  ],
  ['Flare', 'M21 2Q21 11 29 15L31 9Q45 32 23 40Q31 32 20 24Q20 32 12 35Q0 28 9 13L13 19Q13 10 21 2'],
  ['Bolts', 'M18 2H36L22 17H36L8 41L17 23H5Z'],
  ['Kings', 'M2 9L14 19L21 4L28 19L40 9L35 30H7ZM7 33H35V37H7ZM21 17L18 22L21 27L24 22Z'],
  [
    'Wolves',
    'M2 3L15 10L21 8L27 10L40 3L35 21L38 27L30 25L21 40L12 25L4 27L7 21ZM10 15L18 18L18 22L12 20ZM32 15L24 18V22L30 20ZM17 28L21 33L25 28Z',
  ],
  [
    'Comets',
    'M2 3L21 11L16 3L32 14Q48 27 32 37Q20 44 10 28L2 15L12 20ZM25 16A9 9 0 1 0 25.01 16M25 20A5 5 0 1 0 25.01 20',
  ],
  [
    'Owls',
    'M2 6L21 12L40 6L35 19Q35 30 21 39Q7 30 7 19ZM14 14A6 6 0 1 0 14.01 14M28 14A6 6 0 1 0 28.01 14M14 17A3 3 0 1 0 14.01 17M28 17A3 3 0 1 0 28.01 17M18 26L21 32L24 26Z',
  ],
  ['Peaks', 'M1 35L13 12L17 19L25 3L41 35ZM25 13L18 27L25 22L30 25Z'],
  ['Vipers', 'M4 11L15 4H36L30 12H16L13 16H32L39 22L33 34H24L21 40L18 34H5L11 26H27L29 23H9ZM23 7H29L24 10Z'],
  [
    'Suns',
    'M21 1L25 9L35 6L33 16L41 21L33 26L36 36L25 33L21 41L16 33L6 36L9 26L1 21L9 16L6 6L16 9ZM21 11A10 10 0 1 0 21.01 11M21 15A6 6 0 1 0 21.01 15',
  ],
  ['Falcons', 'M2 5L31 12L40 22L30 20L15 39L17 26L7 22L19 20L4 15L19 14ZM22 14L28 18L30 15Z'],
  ['Pines', 'M21 1L34 17H28L38 26H31L41 35H25V40H17V35H1L11 26H4L14 17H8Z'],
  [
    'Knights',
    'M4 17Q6 3 21 3Q36 3 38 17L21 23ZM7 21L18 25V39L9 32ZM35 21L24 25V39L33 32ZM12 14L21 17L30 14L21 11Z',
  ],
  [
    'Stars',
    'M21 1L27 14L41 16L30 26L33 40L21 33L9 40L12 26L1 16L15 14ZM21 13L18 20L11 21L17 25L16 31L21 27L26 31L25 25L31 21L24 20Z',
  ],
  [
    'Bulls',
    'M2 3Q7 13 15 10L21 8L27 10Q35 13 40 3Q42 17 34 19L30 34L21 39L12 34L8 19Q0 17 2 3ZM12 16L18 20V23L13 21ZM30 16L24 20V23L29 21ZM15 29L16 32H19L18 29ZM27 29L26 32H23L24 29Z',
  ],
  ['Jets', 'M18 16L21 1L24 16L40 26V30L24 26V33L30 38L21 36L12 38L18 33V26L2 30V26Z'],
  [
    'Spurs',
    'M4 4H14L17 11H12V21Q21 33 30 21V11H25L28 4H38V24L25 34L21 41L17 34L4 24ZM21 11L23 16L28 18L23 20L21 25L19 20L14 18L19 16Z',
  ],
  ['Ravens', 'M1 8L15 14L21 5L27 14L41 8L36 21L27 26L33 37L21 32L9 37L15 26L6 21ZM15 16L21 24L27 16L21 19Z'],
  ['Diamonds', 'M2 15L12 4H30L40 15L21 39ZM9 15H17L20 8H14ZM33 15H25L22 8H28ZM16 19L21 30L26 19Z'],
  ['Aces', 'M21 2L41 38H30L21 18L12 38H1ZM21 25L27 37H15Z'],
]
export const palette = [
  ['Mint', '#12e5c1'],
  ['Sky', '#54caff'],
  ['Royal', '#436dff'],
  ['Indigo', '#7752ec'],
  ['Orchid', '#bb64ef'],
  ['Rose', '#f54c98'],
  ['Red', '#ee3640'],
  ['Blaze', '#ff6126'],
  ['Amber', '#ffad23'],
  ['Lemon', '#f5dd43'],
  ['Lime', '#9fda38'],
  ['Green', '#1eb960'],
  ['Forest', '#08785b'],
  ['Wine', '#982448'],
  ['Slate', '#536078'],
  ['Ivory', '#fff2cc'],
]
export function identity(logo = 0, color = 0) {
  const [name, path] = clubs[logo]
  const hex = palette[color][1]
  const [r, g, b] = rgb(hex)
  const ink = r * 0.299 + g * 0.587 + b * 0.114 > 148 ? '#16171c' : '#fff7e1'
  return { logo, color, name, path, hex, ink }
}
const rgb = (hex) =>
  hex
    .slice(1)
    .match(/../g)
    .map((n) => parseInt(n, 16))
export const homeTeam = (r) => identity(r?.brand?.logo, r?.brand?.color)
const firstNames = ['Andre', 'Marcus', 'Luis', 'Dante', 'Micah', 'Leon', 'Owen', 'Keon', 'Eli', 'Hector', 'Sam', 'Russell', 'Glen', 'Jamal', 'Victor', 'Drew']
const lastNames = ['Wade', 'Vega', 'Salazar', 'Bishop', 'Okafor', 'Long', 'Walsh', 'Hunt', 'Brooks', 'Nash', 'Price', 'Diaz', 'Porter', 'Chan', 'Cross', 'Owens']
const styles = ['spacing', 'screens', 'zone', 'press', 'balanced']

// A school keeps its staff for the season, including rematches in a later bracket.
export function visitingCoach(seed, school) {
  let hash = seed ^ 0x51f15e
  for (const letter of school) hash = Math.imul(hash ^ letter.charCodeAt(0), 16777619)
  hash = Math.imul(hash ^ (hash >>> 16), 0x85ebca6b) >>> 0
  return {
    id: 'visitor_' + (hash % 10),
    name: firstNames[(hash >>> 12) % firstNames.length] + ' ' + lastNames[(hash >>> 20) % lastNames.length],
    style: styles[(hash >>> 6) % styles.length],
  }
}
export function visitor(r, school) {
  const own = homeTeam(r)
  let seed = r.seed
  for (const c of school) seed = Math.imul(seed ^ c.charCodeAt(0), 16777619) >>> 0
  const options = clubs.map((_, i) => i).filter((i) => i !== own.logo)
  const base = rgb(own.hex)
  const colors = palette
    .map((_, i) => i)
    .filter((i) => Math.hypot(...rgb(palette[i][1]).map((v, k) => v - base[k])) > 165)
  return identity(options[seed % options.length], colors[(seed >>> 12) % colors.length])
}
export function badge(t) {
  return `<svg class="crest" style="color:${t.hex}" viewBox="0 0 42 42" aria-hidden="true"><path fill-rule="evenodd" d="${t.path}"/></svg>`
}
export function teamPicker(r, b) {
  const t = homeTeam(r)
  return `<div class="picker" style="--kit:${t.hex}">
 <div class="crests">${clubs.map(([name], i) => b('logo-' + i, badge(identity(i, t.color)) + '<strong>' + name + '</strong>', 'crestpick ' + (i === t.logo ? 'picked' : ''))).join('')}</div>
 <div class="kitpreview">${badge(t)}<h2>${t.name}</h2>
 <div class="swatches">${palette.map(([name, hex], i) => `<button type="button" data-do="season:color-${i}" aria-label="${name}" aria-pressed="${i === t.color}" style="background:${hex};color:${t.ink}">${i === t.color ? '✓' : ''}</button>`).join('')}</div>
 ${b('committeam', 'Next', 'action')}</div></div>`
}
