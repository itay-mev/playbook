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
const fixtures = ['Exhibition', 'Challenge', 'Round of 16', 'Quarterfinal', 'Semifinal', 'Final']
const labels = ['Exhibition', 'Camp', 'Challenge', 'Last 16', 'Quarters', 'Semis', 'Final']
const roles = ['PG', 'SG', 'SF', 'PF', 'C']
const skills = ['Shooter', 'Playmaker', 'Stopper', 'Rebounder', 'Slasher']
const ids = Object.keys(catalog.coaches)
const offense = Object.keys(catalog.cards).filter((id) => catalog.cards[id].kind === 'offense')
const defense = Object.keys(catalog.cards).filter((id) => catalog.cards[id].kind === 'defense')
const key = (i) => 'playbook.season.v1.' + i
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
function candidate(seed, i, level = 0) {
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
function numberFor(r, p) {
  const n = { ...p }
  while (r.roster.some((other) => other.n === n.n)) n.n = (n.n % 99) + 1
  return n
}
function opponent(r) {
  const seed = r.seed + r.act * 12017 + r.round * 317
  const name = r.round < 2 ? r.friendlies[r.round] : r.bracket[1]
  const i = clubs.indexOf(name)
  const tier = r.act * 2 + [-5, 0, 0, 1, 2, 3][r.round]
  const visitors = Array.from({ length: 10 }, (_, j) => candidate(seed + 194, j < 5 ? j * 2 : j + 5, tier))
  return {
    opponent: name,
    rival: ids[i % ids.length],
    offense: offense[i % offense.length],
    defense: defense[i % defense.length],
    visitors,
  }
}
function schedule(r) {
  const teams = draw(clubs, random(r.seed + r.act * 149), 16)
  r.friendlies = teams.slice(-2)
  r.bracket = ['Tide', ...teams.slice(0, 15)]
  r.round = 0
}
function read(i) {
  try {
    const data = JSON.parse(localStorage.getItem(key(i)))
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
      localStorage.setItem(key(this.current.slot), JSON.stringify(this.current))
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
      '<div class="season">' + (this.warn ? '<p>' + this.warn + '</p>' : '') + body + '</div>',
      'season',
    )
    document.querySelector('.modal').scrollTop = 0
  }
  menu() {
    const b = this.button.bind(this)
    let html =
      '<div class="micro">Three acts &nbsp; / &nbsp; Single elimination</div><p>Draft seven players and take Tide through three tournaments. Lead-in losses are safe. A bracket loss ends your run.</p>'
    for (let i = 0; i < 3; i++) {
      const r = read(i),
        complete = r?.outcome
      const info = r
        ? (r.coach ? catalog.coaches[r.coach].name : 'Coach selection') +
          ' &nbsp; / &nbsp; ' +
          (complete ||
            'Act ' +
              (r.act + 1) +
              ' · ' +
              (r.roster.length < 7
                ? 'Draft ' + r.roster.length + '/7'
                : r.reward
                  ? 'Rewards'
                  : fixtures[r.round]))
        : 'Start a new campaign'
      html += b(
        'slot-' + i,
        '<b>Slot 0' +
          (i + 1) +
          '</b><span>' +
          info +
          '</span>' +
          (r ? (complete ? 'Review' : 'Resume') : 'New'),
        'item',
      )
    }
    html +=
      '<hr><div class="row">' +
      b('exhibition', 'Quick game') +
      (this.current ? b('hub', 'Current season') : '') +
      '</div>'
    this.show('Campaign', html, 'slots')
  }
  exit() {
    if (this.page === 'slots') {
      if (this.current) {
        this.current = null
        this.ui.fresh()
      } else this.ui.close()
    } else if (
      this.page === 'hub' ||
      this.page === 'draft' ||
      this.page === 'coaches' ||
      this.page === 'reward' ||
      this.page === 'event'
    )
      this.menu()
    else if (this.current) this.hub()
    else this.menu()
  }
  start(slot) {
    const r = (this.current = {
      version: 1,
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
    if (!r.coach) {
      return this.show(
        'Choose a coach',
        ids
          .map((id, i) =>
            b(
              'coach-' + id,
              this.ui.face(i) +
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
      const pair = [candidate(r.seed, i * 2), candidate(r.seed, i * 2 + 1)]
      return this.show(
        'Draft your team',
        '<div class="micro">' +
          catalog.coaches[r.coach].name +
          ' &nbsp; / &nbsp; Pick ' +
          (i + 1) +
          ' of 7 &nbsp; / &nbsp; ' +
          (roles[i] || 'Reserve') +
          '</div><div class="choices">' +
          pair
            .map((p, k) =>
              b(
                'draft-' + k,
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
          r.roster.map((p) => this.line(p)).join('') +
          '<hr>' +
          b('fill', 'Fill remaining spots'),
        'draft',
      )
    }
    if (r.reward) return this.reward()
    if (r.event) return this.event()
    const wins = r.results.filter((x) => x.home > x.away).length
    let html =
      '<div class="micro">Slot 0' +
      (r.slot + 1) +
      ' &nbsp; / &nbsp; ' +
      catalog.coaches[r.coach].name +
      ' &nbsp; / &nbsp; ' +
      wins +
      ' W &nbsp; ' +
      (r.results.length - wins) +
      ' L</div>'
    if (!r.outcome) {
      const next = opponent(r),
        idx = r.round ? r.round + 1 : 0
      html +=
        '<div class="lane">' +
        labels
          .map((s, i) => '<div class="' + (i < idx ? 'done' : i === idx ? 'now' : '') + '">' + s + '</div>')
          .join('') +
        '</div>'
      html +=
        '<article><div class="micro">' +
        fixtures[r.round] +
        ' &nbsp; / &nbsp; ' +
        (r.round < 2 ? 'Lead-in' : 'Win or go home') +
        '</div><h2>Tide &nbsp; vs &nbsp; ' +
        next.opponent +
        '</h2>' +
        catalog.coaches[next.rival].name +
        ' · ' +
        catalog.cards[next.offense].name +
        ' / ' +
        catalog.cards[next.defense].name +
        '</article>'
      html +=
        '<div class="row">' +
        b('play', 'Prepare game', 'action') +
        b('bracket', 'Bracket') +
        b('team', 'Team & deck') +
        b('slots', 'Save slots') +
        '</div>'
    } else
      html +=
        '<h2>' +
        r.outcome +
        '</h2><div class="row">' +
        b('team', 'Team & deck') +
        b('slots', 'Save slots') +
        b('replace', 'Start over') +
        '</div>'
    if (r.results.length)
      html +=
        '<hr><div class="micro">Results</div>' +
        r.results
          .slice()
          .reverse()
          .map(
            (m) =>
              '<div class="item"><b>Act ' +
              (m.act + 1) +
              ' · ' +
              fixtures[m.round] +
              '</b><span>' +
              m.opponent +
              '</span>' +
              (m.home > m.away ? 'W' : 'L') +
              ' &nbsp; ' +
              m.home +
              ' – ' +
              m.away +
              '</div>',
          )
          .join('')
    this.show(r.outcome ? 'Season recap' : 'Act ' + (r.act + 1) + ' / 3', html)
  }
  line(p) {
    return (
      '<div class="item"><b>#' +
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
    const result = { act: r.act, round: r.round, opponent: g.opponent, home, away }
    r.results.push(result)
    r.roster = [...g.home, ...g.reserves[0]].map((p) => r.roster.find((q) => q.id === p.id))
    const rng = random(r.seed + r.results.length * 137)
    if (home < away && r.round >= 2) r.outcome = 'Eliminated'
    else if (r.round === 5 && r.act === 2) r.outcome = 'Champions'
    else if (home > away) {
      const earned = draw(
        Object.keys(catalog.tendencies).filter((t) => !r.tendencies.includes(t)),
        rng,
        1,
      )[0]
      if (earned) r.tendencies.push(earned)
      r.reward = { earned, offers: draw(Object.keys(catalog.cards), rng, 3) }
    } else this.advance()
    this.save()
    this.hub()
  }
  reward() {
    const r = this.current,
      b = this.button.bind(this),
      m = r.results.at(-1)
    let html = '<div class="micro">Tide ' + m.home + ' – ' + m.away + ' ' + m.opponent + '</div>'
    if (r.reward.earned) html += '<h2>New tendency</h2>' + this.ui.list([r.reward.earned], catalog.tendencies)
    html +=
      '<h2>Draft a card</h2>' +
      r.reward.offers
        .map((id, i) =>
          b(
            'reward-' + i,
            '<b>' + catalog.cards[id].name + '</b><span>' + this.ui.format(catalog.cards[id]) + '</span>',
            'item',
          ),
        )
        .join('')
    this.show('Victory', html + b('skip', 'Skip card'), 'reward')
  }
  advance() {
    const r = this.current,
      last = r.results.at(-1),
      rng = random(r.seed + 1741 * r.results.length)
    r.reward = null
    if (r.round === 0 && last.home > last.away) r.event = 'camp'
    if (r.round === 1 && last.home > last.away && r.roster.length < 10) r.event = 'sign'
    if (r.round >= 2) {
      const teams = ['Tide']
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
    return Array.from({ length: r.event === 'sign' ? 1 : 3 }, (_, i) => candidate(seed, 10 + i, 2 + r.act))
  }
  event() {
    const r = this.current,
      b = this.button.bind(this),
      offers = this.offers()
    if (r.event === 'camp')
      return this.show(
        'Training camp',
        '<p>Improve one player by 4 OVR, or run a team drill for +1 OVR each.</p>' +
          r.roster.map((p, i) => b('train-' + i, p.name + ' · ' + p.skill + ' OVR', 'item')).join('') +
          b('drill', 'Team drill'),
        'event',
      )
    const trade = r.event === 'trade',
      sign = r.event === 'sign'
    let html = trade
      ? '<p>Trade one player for a new signing or keep this roster.</p>'
      : sign
        ? '<p>A free agent wants to join the team.</p>'
        : '<p>Sign up to two players. At ten players, a signing replaces a reserve.</p>'
    html += offers
      .map((p, i) =>
        r.picks?.includes(i)
          ? ''
          : b(
              'offer-' + i,
              '<b>' + p.name + '</b><span>' + p.role + ' · ' + p.specialty + '</span>' + p.skill + ' OVR',
              'item',
            ),
      )
      .join('')
    this.show(
      trade ? 'Trade window' : sign ? 'Free agent' : 'Tryouts',
      html + b('pass', 'Keep roster'),
      'event',
    )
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
    if (op === 'slot') {
      const saved = read(i)
      if (!saved) return this.start(i)
      this.current = saved
      return this.hub()
    }
    if (!r) return this.menu()
    if (op === 'replace')
      return this.show(
        'Replace this season?',
        '<p>Starting again replaces the finished run in slot ' +
          (r.slot + 1) +
          '.</p><div class="row">' +
          b('hub', 'Cancel') +
          b('confirm', 'Replace') +
          '</div>',
        'confirm',
      )
    if (op === 'confirm') return this.start(r.slot)
    if (op === 'coach') {
      r.coach = v
      r.deck = [...catalog.base_deck, ...catalog.coaches[v].grants]
    }
    if (op === 'draft' || op === 'fill') {
      do {
        r.roster.push(candidate(r.seed, r.roster.length * 2 + (i || 0)))
      } while (op === 'fill' && r.roster.length < 7)
    }
    if (op === 'play') {
      const next = opponent(r)
      return this.ui.fresh(r.coach, { ...r, ...next }, r.seed + r.results.length * 271)
    }
    if (op === 'bracket') {
      let body = '<p>' + r.bracket.length + ' teams remain.</p><div class="rivals">'
      for (let j = 0; j < r.bracket.length; j += 2)
        body += '<div>' + r.bracket[j] + ' &nbsp; / &nbsp; ' + r.bracket[j + 1] + '</div>'
      return this.show('Tournament', body + '</div><hr>' + b('hub', 'Back'), 'subpage')
    }
    if (op === 'team')
      return this.show(
        'Team & deck',
        r.roster.map((p) => this.line(p)).join('') +
          '<h2>Tendencies</h2>' +
          this.ui.list(r.tendencies, catalog.tendencies) +
          '<h2>Full deck</h2>' +
          this.ui.list(r.deck) +
          b('hub', 'Back'),
        'subpage',
      )
    if (op === 'reward') {
      if (r.deck.length >= 20) {
        this.newCard = r.reward.offers[i]
        return this.show(
          'Replace a card',
          r.deck.map((id, j) => b('swap-' + j, catalog.cards[id].name, 'item')).join('') + b('hub', 'Cancel'),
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
              j < 5 && r.event !== 'trade' ? '' : b('change-' + j, p.name + ' · ' + p.skill + ' OVR', 'item'),
            )
            .join('') + b('hub', 'Cancel'),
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
