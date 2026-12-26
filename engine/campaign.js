import { homeTeam, visitor, badge, teamPicker, clubs as mascots, palette } from './teams.js'
import { maps, leg, visit, choices, stops, fixture, startRound, resolveStop, trial, gainTendency } from './journey.js'
import { draft, confetti, flyJersey, portrait, thumbnail } from './cinema.js'
import { atlas } from './atlas.js'
import { catalog } from './game.js'
const names = [
  'Jordan',
  'Casey',
  'Riley',
  'Morgan',
  'Avery',
  'Devin',
  'Kai',
  'Sam',
  'Taylor',
  'Cameron',
  'Quinn',
  'Logan',
  'Micah',
  'Rowan',
  'Emerson',
  'Warren',
  'Parker',
  'Andre',
  'Malik',
  'Sterling',
  'Zion',
  'Terrence',
  'Drew',
  'Wesley',
  'Julian',
  'Finley',
  'Jesse',
  'Rafael',
]
const family = [
  'Brooks',
  'Grant',
  'Price',
  'Adams',
  'Ward',
  'Bryant',
  'Collins',
  'Clark',
  'Ellis',
  'Ford',
  'Foster',
  'Morris',
  'Parker',
  'Lee',
  'Grant',
  'Mills',
  'Cole',
  'Reyes',
  'James',
  'Brooks',
  'Fisher',
  'Perry',
  'Martin',
  'King',
  'Okafor',
  'Barnes',
  'Cooper',
  'Thomas',
]
const clubs = [
  'North Harbor',
  'Redwood',
  'Copper State',
  'Lake City',
  'Blue Ridge',
  'Iron Valley',
  'Desert Tech',
  'Pine Coast',
  'Capital U',
  'Summit College',
  'Westfield',
  'Cedar Point',
  'Metro A&M',
  'Golden Plains',
  'Stonebridge',
  'Southport',
]
const league = clubs.slice(0, 15)
const national = [
  ...league,
  'Fox River',
  'Magnolia State',
  'Grand Mesa',
  'Fairmont Tech',
  'New Albion',
  'Bayfield',
  'Ashford',
  'Sun Valley',
  'Lakeview A&M',
  'West Rock',
  'Kingston State',
  'Ridgeline',
  'Rose Hill',
  'Fulton',
  'Hawthorn',
  'East Canyon',
  'Northbridge',
  'Silver Falls',
  'Pioneer Tech',
  'Clayton State',
  'Fort Mason',
  'Eastern Plains',
  'Pacific Crest',
  'Granite City',
  'Linden College',
  'Coastal Tech',
  'Jackson Ridge',
  'High Desert',
  'Oak Grove',
  'Valor State',
  'Brookside',
  'Red Sands',
  'Mountain Tech',
  'Palmer',
  'Union Park',
  'Port Davis',
  'Greenwood',
  'Delta State',
  'South Ridge',
  'Lakeshore',
  'Central City',
  'Millbrook',
  'Crestview',
  'Maple State',
  'Eastgate',
  'Falls College',
  'Briarwood',
  'Red Hill',
]
function lookFor(r, p) {
  const used = new Set(r.roster.map((q) => q.look))
  const options = [0, 1, 2, 3, 4, 10, 11, 12, 13, 14, 20, 21, 22].filter((k) => !used.has(k))
  return options[p.n % options.length]
}
const roles = ['PG', 'SG', 'SF', 'PF', 'C']
const skills = ['Shooter', 'Playmaker', 'Stopper', 'Rebounder', 'Slasher']
const ids = Object.keys(catalog.coaches)
const offense = Object.keys(catalog.cards).filter((id) => catalog.cards[id].kind === 'offense')
const defense = Object.keys(catalog.cards).filter((id) => catalog.cards[id].kind === 'defense')
const slotKey = (i) => 'playbook.season.v1.' + i
function random(seed) {
  let x = seed >>> 0
  return (n) => {
    x = (Math.imul(x, 1664525) + 1013904223) >>> 0
    return Math.floor((x * n) / 4294967296)
  }
}
function draw(arr, rng, count) {
  const options = arr.slice(),
    out = []
  while (options.length && out.length < count) out.push(options.splice(rng(options.length), 1)[0])
  return out
}
export function cardOffers(r, rng) {
  const history = r.lastOffered ??= {}
  return [['assignment'], ['adjustment'], ['offense', 'defense']].map((kinds) => {
    const pool = Object.keys(catalog.cards).filter((id) => kinds.includes(catalog.cards[id].kind))
    const fresh = pool.filter((id) => !r.deck.includes(id))
    const group = fresh.length ? fresh : pool
    // Rotate even skipped cards. Only break ties with the fixture seed.
    const oldest = Math.min(...group.map((id) => history[id] || 0))
    const due = group.filter((id) => (history[id] || 0) === oldest)
    const choice = due[rng(due.length)]
    history[choice] = leg(r) + 1
    return choice
  })
}
export function candidate(seed, i, level = 0) {
  const rnd = random(seed + i * 971)
  const role = i < 10 ? Math.floor(i / 2) : rnd(5)
  return {
    id: seed + '-' + i,
    name: names[(i + seed) % names.length] + ' ' + family[rnd(family.length)],
    n: 1 + ((seed + 17 * i) % 95),
    role: roles[role],
    skill: 65 + rnd(7) + level,
    height: [1.85, 1.91, 1.97, 2.05, 2.13][role] + (rnd(7) - 3) * 0.01,
    specialty: skills[(rnd(5) + i) % 5],
  }
}
function draftPair(r) {
  const offset = r.roster.length * 2
  const pair = [candidate(r.seed, offset), candidate(r.seed, offset + 1)]
  pair[0].look = lookFor(r, pair[0])
  pair[1].look = lookFor({ roster: [...r.roster, pair[0]] }, pair[1])
  return pair
}
function numberFor(r, p) {
  const n = { ...p }
  while (r.roster.some((other) => other.n === n.n)) n.n = (n.n % 99) + 1
  return n
}
export function opponent(r) {
  const seed = r.seed + r.act * 12017 + r.round * 317
  const name = r.round < startRound(r) ? r.friendlies[r.round] : r.bracket[1]
  const i = Math.max(0, name === 'Southport' ? 15 : national.indexOf(name))
  const tier = r.act * 2 + [-5, 0, 0, 1, 2, 3][r.round]
  const visitors = Array.from({ length: 10 }, (_, j) => candidate(seed + 194, j < 5 ? j * 2 : j + 5, tier))
  return {
    opponent: name,
    awayKit: visitor(r, name),
    rival: ids[i % ids.length],
    offense: offense[i % offense.length],
    defense: defense[i % defense.length],
    visitors,
  }
}
export function schedule(r) {
  const rng = random(r.seed + r.act * 149)
  r.bracketStart = maps[r.act].start
  r.friendlies = draw(league, rng, r.bracketStart)
  const field = r.act === 1 ? league : r.act === 0 ? national.slice(15) : national
  r.bracket = [homeTeam(r).name, ...draw(field, rng, 2 ** (6 - r.bracketStart) - 1)]
  r.round = 0
}
function read(i) {
  try {
    const data = JSON.parse(localStorage.getItem(slotKey(i)))
    return data?.version === 1 && data.slot === i ? data : null
  } catch {
    return null
  }
}
export class Campaign {
  constructor(ui) {
    this.ui = ui
    this.current = null
    this.page = ''
    this.warn = ''
  }
  save() {
    try {
      localStorage.setItem(slotKey(this.current.slot), JSON.stringify(this.current))
      this.warn = ''
    } catch {
      this.warn = 'Saving is unavailable. This session can still continue.'
    }
  }
  button(action, label, cls = 'icon') {
    return this.ui.act('season:' + action, label, cls)
  }
  show(title, body, page = 'hub') {
    this.page = page
    this.ui.panel(
      title,
      '<div class="season page-' +
        page +
        '">' +
        (this.warn ? '<p>' + this.warn + '</p>' : '') +
        body +
        '</div>',
      'season',
    )
  }
  menu() {
    const b = this.button.bind(this)
    let html = ''
    for (let i = 0; i < 3; i++) {
      const r = read(i),
        complete = r?.outcome
      const team = homeTeam(r)
      const info = !r
        ? ''
        : r.chooseMode
          ? 'New season'
          : (r.tour ? 'Normal' : 'Hardcore') +
            ' · ' +
            (complete ||
              (r.choosing
                ? 'Team selection'
                : !r.coach
                  ? 'Coach selection'
                  : r.roster.length < 7
                    ? 'Draft ' + r.roster.length + '/7'
                    : 'Act ' + (r.act + 1) + ' · ' + fixture(r)))
      html +=
        '<div class="slotrow">' +
        b(
          'slot-' + i,
          '<strong>0' +
            (i + 1) +
            '</strong>' +
            (r && !r.choosing && !r.chooseMode ? badge(team) + '<b>' + team.name + '</b>' : '') +
            '<span>' +
            info +
            '</span><em>' +
            (r ? (complete ? 'Review' : 'Resume') : 'New') +
            '</em>',
          'item',
        ) +
        (r
          ? this.ui.act(
              'season:delete-' + i,
              '<svg viewBox="0 0 24 24"><path d="M3 6h18M9 6V3h6v3M6 6l1 15h10l1-15M10 10v7M14 10v7"/></svg>',
              'icon trash',
              'Delete slot ' + (i + 1),
            )
          : '') +
        '</div>'
    }
    this.show('Campaign', html + b('exhibition', 'Quick Game', 'action quick'), 'slots')
  }
  exit() {
    if (this.page === 'slots') return this.ui.home()
    if (this.page === 'identity') {
      this.current.chooseMode = true
      this.save()
      return this.hub()
    }
    if (this.page === 'coaches') {
      this.current.choosing = true
      this.save()
      return this.hub()
    }
    if (this.page === 'workshop') return this.stop('workshop')
    if (this.page === 'subpage' || (this.page === 'film' && this.current?.event)) return this.hub()
    return this.menu()
  }
  start(slot, chooseMode = false) {
    const r = (this.current = {
      version: 1,
      chooseMode,
      choosing: chooseMode,
      brand: { logo: 0, color: 0 },
      slot,
      seed: Math.floor(Math.random() * 900000) + 11,
      act: 0,
      round: 0,
      roster: [],
      deck: [],
      tendencies: [],
      results: [],
    })
    schedule(r)
    this.save()
    this.hub()
  }
  hub() {
    const r = this.current,
      b = this.button.bind(this)
    if (!r) return this.menu()
    if (r.chooseMode)
      return this.show(
        'Campaign',
        '<div class="choices">' +
          b('mode-normal', '<strong>Normal</strong>Retry losses', 'panel') +
          b('mode-hardcore', '<strong>Hardcore</strong>One loss ends the season', 'panel') +
          '</div>',
        'difficulty',
      )
    if (r.choosing) return this.show('Choose your team', teamPicker(r, b), 'identity')
    if (!r.coach) {
      return this.show(
        'Choose a coach',
        ids
          .map((id) =>
            b(
              'coach-' + id,
              this.ui.face(id) +
                '<b>' +
                catalog.coaches[id].name +
                '</b><span>' +
                this.ui.format(catalog.coaches[id]) +
                '</span>',
              'item',
            ),
          )
          .join(''),
        'coaches',
      )
    }
    if (r.roster.length < 7) {
      const i = r.roster.length
      const pair = draftPair(r)
      this.show(
        'Draft',
        '<div class="micro">' +
          catalog.coaches[r.coach].name +
          ' &nbsp; / &nbsp; Pick ' +
          (i + 1) +
          ' of 7 &nbsp; / &nbsp; ' +
          (roles[i] || 'Reserve') +
          '</div>' +
          draft(r, pair, b) +
          b('fill', 'Fill remaining spots'),
        'draft',
      )
      return this.ui.recruits?.(pair)
    }
    if (r.reward) return this.reward()
    if (r.event) return this.event()
    if (visit(r)?.replay) return this.screening()
    if (r.pending) return this.stop(r.pending)
    if (!r.outcome) {
      return this.show(maps[r.act].name, atlas(r, opponent(r), b, catalog, this.ui.format), 'map')
    }
    this.show(
      'Season recap',
      (r.outcome === 'Champions' ? confetti() : '') +
        '<div class="recap"><h2>' +
        r.outcome +
        '</h2>' +
        b('team', 'Roster') +
        b('deck', 'Deck') +
        b('replace', 'Start over') +
        '</div>' +
        this.history(),
    )
  }
  history() {
    const r = this.current
    return r.results
      .slice()
      .reverse()
      .map((m) => {
        const record = r.journal?.[6 * m.act + m.round]
        return (
          '<div class="item"><b>Act ' +
          (m.act + 1) +
          ' · ' +
          fixture(m) +
          '</b><span>' +
          m.opponent +
          (record
            ? '<br><em>' +
              stops[record.id][0] +
              ' · ' +
              record.note.replace('Next game', 'Game only') +
              '</em>'
            : '') +
          '</span>' +
          (m.home > m.away ? 'W' : 'L') +
          ' &nbsp; ' +
          m.home +
          ' – ' +
          m.away +
          '</div>'
        )
      })
      .join('')
  }
  screening(prospect) {
    const r = this.current,
      record = visit(r),
      p = prospect || record.player
    const shots = prospect ? trial(r, p).shots : record.shots
    const b = this.button.bind(this)
    const marks = shots
      .map(
        (hit, i) =>
          '<span class="' +
          (hit ? 'hit' : 'miss') +
          '" style="--delay:' +
          (i * 2.1 + 1.37) +
          's">' +
          (hit ? '✓' : '×') +
          '</span>',
      )
      .join('')
    this.show(
      prospect ? 'Tryouts' : 'Shooting trial',
      '<div class="filmhead"><strong>#' +
        p.n +
        ' ' +
        p.name +
        '</strong></div><div class="filmfoot"><div class="row tally">' +
        marks +
        '</div><strong class="verdict">' +
        (prospect ? shots.filter(Boolean).length + ' / 5' : record.note) +
        '</strong>' +
        b(prospect ? 'hub' : 'continue', 'Next', 'action') +
        '</div>',
      'film',
    )
    this.ui.practice?.(
      {
        ...p,
        look: p.look ?? r.roster.find((q) => q.id === p.id)?.look ?? lookFor(r, p) ?? r.roster[5].look,
      },
      shots,
    )
  }
  stop(id, index) {
    const r = this.current,
      b = this.button.bind(this)
    if (visit(r) || !choices(r).includes(id)) return this.hub()
    if (r.pending && r.pending !== id) return this.hub()
    r.pending = id
    this.save()
    this.stopId = id
    if (id === 'draw' || id === 'workout' || id === 'locker') return this.command('take')
    this.cardSlot = index
    const [title, copy] = stops[id]
    let html = id === 'trial' ? '<div class="micro">' + copy + '</div>' : ''
    if (id === 'clinic' || id === 'trial') {
      html +=
        '<div class="candidates">' +
        r.roster
          .map((p, i) =>
            b(
              'take-' + i,
              portrait(p, homeTeam(this.current)) +
                '<div><b>' +
                p.name +
                '</b><br>' +
                p.role +
                ' · ' +
                p.specialty +
                ' · ' +
                p.skill +
                ' OVR' +
                (id === 'trial' ? '<br>Shot chance ' + (trial(r, p).chance * 100).toFixed(1) + '%' : '') +
                '</div>',
              'item',
            ),
          )
          .join('') +
        '</div>'
    } else if (id === 'film' || id === 'workshop') {
      const replacing = Number.isInteger(index)
      const from = r.deck[index]
      if (replacing) html += '<h2>Replace ' + catalog.cards[from].name + ' with</h2>'
      const options = replacing
        ? Object.keys(catalog.cards).filter(
            (k) => k !== from && catalog.cards[k].kind === catalog.cards[from].kind,
          )
        : r.deck
      html +=
        '<div class="candidates">' +
        options
          .map((k, i) =>
            b(
              replacing ? 'install-' + k : id === 'film' ? 'take-' + i : 'edit-' + i,
              thumbnail(k) +
                '<div><b>' +
                catalog.cards[k].name +
                '</b><br>' +
                catalog.cards[k].kind +
                ' · ' +
                catalog.cards[k].cost +
                ' energy' +
                (replacing ? '<br>' + this.ui.format(catalog.cards[k]) : '') +
                '</div>',
              'item',
            ),
          )
          .join('') +
        '</div>'
    }
    this.show(title, html, Number.isInteger(index) ? 'workshop' : 'decision')
  }
  line(p) {
    return (
      '<div class="item">' +
      portrait(p, homeTeam(this.current)) +
      '<b>#' +
      p.n +
      ' &nbsp; ' +
      p.name +
      '</b><span>' +
      p.role +
      ' · ' +
      p.specialty +
      '</span>' +
      p.skill +
      ' OVR</div>'
    )
  }
  finish(g) {
    const r = this.current
    if (!r || this.finished === g) return this.hub()
    this.finished = g
    const [home, away] = g.score
    const result = {
      bracketStart: startRound(r),
      act: r.act,
      round: r.round,
      opponent: g.opponent,
      home,
      away,
    }
    r.results.push(result)
    r.roster = [...g.home, ...g.reserves[0]].map((p) => r.roster.find((q) => q.id === p.id))
    if (home < away && r.tour) {
      r.rematches = (r.rematches || 0) + 1
      this.save()
      return this.hub()
    }
    r.prep = null
    r.rematches = 0
    const rng = random(r.seed + (leg(r) + 1) * 137)
    if (home < away) r.outcome = 'Eliminated'
    else if (r.round === 5 && r.act === 2) r.outcome = 'Champions'
    else if (home > away) {
      const earned = r.round === 5 ? gainTendency(r) : undefined
      r.reward = { earned, offers: cardOffers(r, rng) }
    } else this.advance()
    this.save()
    this.hub()
  }
  reward() {
    const r = this.current,
      b = this.button.bind(this),
      m = r.results.at(-1)
    let html =
      '<div class="micro">' + homeTeam(r).name + ' ' + m.home + ' – ' + m.away + ' ' + m.opponent + '</div>'
    if (r.reward.earned) html += '<h2>New tendency</h2>' + this.ui.list([r.reward.earned], catalog.tendencies)
    html +=
      '<h2>Draft a card</h2>' +
      r.reward.offers
        .map((id, i) =>
          b(
            'reward-' + i,
            thumbnail(id) +
              '<b>' +
              catalog.cards[id].name +
              '</b><span>' +
              this.ui.format(catalog.cards[id]) +
              '</span>',
            'item',
          ),
        )
        .join('')
    this.show(
      m.round === 5 ? maps[m.act].name + ' champions' : 'Victory',
      (m.round === 5 ? confetti() : '') + html + b('skip', 'Skip card'),
      'reward',
    )
  }
  advance() {
    const r = this.current,
      last = r.results.at(-1),
      rng = random(r.seed + 1741 * (leg(r) + 1))
    r.reward = null
    if (r.round === 0 && r.round < startRound(r) && last.home > last.away) r.event = 'camp'
    if (r.round === 1 && r.round < startRound(r) && last.home > last.away && r.roster.length < 10)
      r.event = 'sign'
    if (r.round >= startRound(r)) {
      const teams = [homeTeam(r).name]
      for (let i = 2; i < r.bracket.length; i += 2) teams.push(r.bracket[i + rng(2)])
      r.bracket = teams
    }
    if (++r.round === 6) {
      r.act++
      schedule(r)
      r.event = 'trade'
      r.picks = []
    }
  }
  offers() {
    const r = this.current
    const seed = r.seed + r.act * 121 + (r.event === 'trade' ? 33 : r.event === 'tryouts' ? 68 : 17)
    const offers = []
    for (let i = 0; i < (r.event === 'sign' ? 1 : 3); i++) {
      const p = numberFor(r, candidate(seed, 10 + i, 2 + r.act))
      const picked = r.roster.find((q) => q.id === p.id)
      p.look = picked?.look ?? lookFor({ roster: [...r.roster, ...offers] }, p)
      offers.push(p)
    }
    return offers
  }
  event() {
    const r = this.current,
      b = this.button.bind(this),
      offers = this.offers()
    if (r.event === 'camp')
      return this.show(
        'Training camp',
        r.roster
          .map((p, i) =>
            b('train-' + i, portrait(p, homeTeam(r)) + p.name + ' · ' + p.skill + ' OVR · +4', 'item'),
          )
          .join('') + b('drill', 'Team drill · +1 each'),
        'event',
      )
    const trade = r.event === 'trade',
      sign = r.event === 'sign'
    let html = offers
      .map((p, i) =>
        r.picks?.includes(i)
          ? ''
          : '<div class="offer">' +
            b(
              'offer-' + i,
              portrait(p, homeTeam(this.current)) +
                '<b>' +
                p.name +
                '</b><span>' +
                p.role +
                ' · ' +
                p.specialty +
                '</span>' +
                p.skill +
                ' OVR',
              'item',
            ) +
            (r.event === 'tryouts' ? b('film-' + i, 'Watch trial') : '') +
            '</div>',
      )
      .join('')
    this.show(trade ? 'Transfer portal' : sign ? 'Recruit' : 'Tryouts', html + b('pass', 'Next'), 'event')
  }
  nextEvent() {
    const r = this.current
    r.event = r.event === 'trade' ? 'tryouts' : null
    r.picks = []
  }
  command(key) {
    const [op, v] = key.split('-'),
      i = Number(v),
      b = this.button.bind(this)
    let r = this.current
    if (op === 'exhibition') {
      this.current = null
      return this.ui.fresh()
    }
    if (op === 'slots') return this.menu()
    if (op === 'delete' && this.page === 'slots' && read(i)) {
      this.ui.confirm('Delete slot ' + (i + 1) + '?', () => {
        try {
          localStorage.removeItem(slotKey(i))
          if (this.current?.slot === i) this.current = null
          this.warn = ''
        } catch {
          this.warn = 'Could not delete this save.'
        }
        this.menu()
      })
      return
    }
    if (op === 'slot') {
      const saved = read(i)
      if (!saved) return this.start(i, true)
      saved.roster.forEach((p, i) => {
        p.look ??= i < 5 ? i : i + 5
      })
      this.current = saved
      return this.hub()
    }
    if (!r) return this.menu()
    if (op === 'replace')
      return this.ui.confirm('Replace slot ' + (r.slot + 1) + '?', () => this.start(r.slot, true), 'Replace')
    if (op === 'mode' && r.chooseMode && ['normal', 'hardcore'].includes(v)) {
      r.tour = v === 'normal'
      r.chooseMode = false
      r.choosing = true
      r.brand ??= { logo: 0, color: 0 }
    }
    if (r.choosing && !r.chooseMode) {
      if (op === 'logo' && mascots[i]) r.brand.logo = i
      if (op === 'color' && palette[i]) r.brand.color = i
      if (op === 'committeam') {
        r.choosing = false
        r.bracket[0] = homeTeam(r).name
      }
    }
    if (op === 'coach') {
      r.coach = v
      r.deck = [...catalog.base_deck, ...catalog.coaches[v].grants]
    }
    if (op === 'draft' || op === 'fill') {
      const origin =
        op === 'draft'
          ? document.querySelector('[data-do="season:draft-' + i + '"] .jersey')?.getBoundingClientRect?.()
          : null
      do {
        const p = draftPair(r)[i || 0]
        r.roster.push(p)
      } while (op === 'fill' && r.roster.length < 7)
      this.save()
      this.ui.sound?.('card')
      this.hub()
      if (r.roster.length === 7)
        this.ui.interlude?.(homeTeam(r).name, 'Draft class', r.roster, '', homeTeam(r))
      else if (origin)
        flyJersey(origin, document.querySelector('.filled:nth-child(' + r.roster.length + ') .jersey'))
      return
    }
    if (op === 'stop') return this.stop(v)
    if (op === 'edit') return this.stop('workshop', i)
    if (op === 'take' || op === 'install') {
      if (!resolveStop(r, this.stopId, op === 'install' ? this.cardSlot : i, v)) return this.hub()
      this.save()
      this.ui.sound?.('card')
      return this.hub()
    }
    if (op === 'continue' && visit(r)?.replay) {
      visit(r).replay = false
      this.save()
      return this.hub()
    }
    if (op === 'film' && r.event === 'tryouts') return this.screening(this.offers()[i])
    if (op === 'play') {
      if (r.outcome || r.event || r.reward || !visit(r) || visit(r).replay) return this.hub()
      const next = opponent(r)
      return this.ui.fresh(r.coach, { ...r, ...next }, r.seed + leg(r) * 271 + (r.rematches || 0) * 104729)
    }
    if (op === 'team')
      return this.show(
        'Roster',
        '<div class="row">' +
          this.ui.face(r.coach) +
          '<h2>' +
          catalog.coaches[r.coach].name +
          '</h2></div>' +
          r.roster.map((p) => this.line(p)).join('') +
          '<h2>Tendencies</h2>' +
          this.ui.list(r.tendencies, catalog.tendencies),
        'subpage',
      )
    if (op === 'deck') return this.show('Deck', this.ui.list(r.deck), 'subpage')
    if (op === 'reward') {
      if (r.deck.length >= 20) {
        this.newCard = r.reward.offers[i]
        return this.show(
          'Replace a card',
          r.deck.map((id, j) => b('swap-' + j, thumbnail(id) + catalog.cards[id].name, 'item')).join(''),
          'subpage',
        )
      }
      r.deck.push(r.reward.offers[i])
      this.advance()
    }
    if (op === 'swap') {
      r.deck[i] = this.newCard
      this.advance()
    }
    if (op === 'skip') this.advance()
    if (op === 'train' || op === 'drill') {
      for (const [j, p] of r.roster.entries())
        p.skill = Math.min(99, p.skill + (op === 'drill' ? 1 : j === i ? 4 : 0))
      this.nextEvent()
    }
    if (op === 'pass') this.nextEvent()
    if (op === 'offer') {
      this.pick = i
      if (r.event === 'trade' || r.roster.length === 10) {
        return this.show(
          'Replace a player',
          r.roster
            .map((p, j) =>
              j < 5 && r.event !== 'trade'
                ? ''
                : b('change-' + j, portrait(p, homeTeam(r)) + p.name + ' · ' + p.skill + ' OVR', 'item'),
            )
            .join(''),
          'subpage',
        )
      }
    }
    if (op === 'offer' || op === 'change') {
      const p = numberFor(r, this.offers()[this.pick])
      if (op === 'change') r.roster[i] = p
      else r.roster.push(p)
      if (r.event !== 'tryouts' || r.picks.push(this.pick) === 2) this.nextEvent()
    }
    this.save()
    this.hub()
  }
}
