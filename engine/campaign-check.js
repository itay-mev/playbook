import { visitor, homeTeam, palette, clubs } from './teams.js'
import { afterShot, inBonus, reachIn, shootingContact } from './officials.js'
import assert from 'node:assert/strict'
import { Campaign, candidate, cardOffers } from './campaign.js'
import { Game, catalog } from './game.js'
import { cardAvailable, cardChallenges, rewardGroups, starterDeck } from './cards.js'
import { playerChallenges } from './profiles.js'
import { eventRoute, choices, visit, resolveStop, trial, gainTendency } from './journey.js'

let game, confirmAction
const slots = new Map()
globalThis.localStorage = {
  removeItem: (k) => slots.delete(k),
  setItem: (k, v) => slots.set(k, v),
  getItem: (k) => slots.get(k),
}
globalThis.document = { querySelector: () => ({}) }
const ui = {
  home() {},
  confirm: (title, ok) => {
    assert.equal(title, 'Are you sure you want to start over?')
    confirmAction = ok
  },
  fresh: (...args) => (game = new Game(...args)),
  face: () => '',
  act: () => '',
  format: () => '',
  list: () => '',
  panel: () => {},
}
const c = new Campaign(ui)
const go = (command) => c.command(command)
const reload = () => {
  const snapshot = JSON.stringify(c.current)
  go('resume')
  assert.equal(JSON.stringify(c.current), snapshot)
}
function stageStop(id) {
  const r = c.current
  r.route[r.round] = [id, 'draw']
  go('stop-' + id)
  if (c.page === 'notice') go('continue')
  if (c.page === 'removal') go('leavecard')
}
const seen = new Set()
{
  const decks = new Set()
  for (const coach of Object.keys(catalog.coaches)) {
    for (const alternate of [false, true]) {
      const deck = starterDeck(coach, alternate)
      assert.equal(new Set(deck).size, 10)
      assert.deepEqual(deck.slice(0, 6), catalog.base_deck)
      assert.deepEqual(deck.slice(6).map((k) => catalog.cards[k].kind), ['offense', 'defense', 'adjustment', 'play'])
      if (!alternate) assert(deck.every((id) => cardAvailable(id, c.profile)))
      assert.deepEqual(new Game(coach, { alternate }).deck, deck)
      decks.add(deck.slice().sort().join(','))
    }
  }
  assert.equal(decks.size, 10)
  for (const id of Object.keys(cardChallenges)) {
    const from = catalog.base_deck.concat('green_light', 'switch_on')
      .find((k) => catalog.cards[k].kind === catalog.cards[id].kind)
    const r = { act: 0, round: 0, route: [['workshop', 'trial']], deck: [from] }
    assert(!resolveStop(r, 'workshop', 0, id, c.profile))
    assert(resolveStop(r, 'workshop', 0, id, { cards: [id] }))
    assert.deepEqual(r.deck, [id])
    const menu = { act: 0, round: 2, deck: Object.keys(catalog.cards).filter((k) => k !== id) }
    assert(!cardOffers(menu, () => 0, c.profile).includes(id))
    menu.round++
    assert(cardOffers(menu, () => 0, { cards: [id] }).includes(id))
  }
}
{
  const r = { deck: catalog.base_deck.slice(), act: 0 }
  const offered = [new Set(), new Set(), new Set()]
  for (r.round = 0; r.round < 6; r.round++) {
    const menu = cardOffers(r, () => 0)
    menu.forEach((id, slot) => {
      assert(!r.deck.includes(id))
      offered[slot].add(id)
    })
  }
  const eligible = Object.entries(catalog.cards).filter(([id]) => !r.deck.includes(id) && cardAvailable(id))
  const counts = rewardGroups.map((group) =>
    eligible.filter(([, card]) => group.includes(card.kind)).length,
  )
  assert.deepEqual(offered.map((ids) => ids.size), counts.map((n) => Math.min(n, 6)))
  const last = { act: 0, round: 5, deck: Object.keys(catalog.cards).filter((k) => k !== 'safe_hands') }
  const before = cardOffers(last, () => 0)
  assert.equal(before[1], 'safe_hands')
  last.act++
  last.round = 0
  const after = cardOffers(last, () => 0)
  assert(after.every((id, i) => id !== before[i]))
  last.round++
  assert.equal(cardOffers(last, () => 0)[1], 'safe_hands')
}
// Active orders follow the same players and possession boundaries as the court.
{
  const g = new Game()
  const [pg, sg, sf, pf, center] = g.home
  const [guard, scorer] = g.away
  scorer.pts = 8
  const play = (id, ...targets) => {
    g.hand = [id]
    assert(g.play(0, targets))
  }
  const affected = (id) => g.affectedPlayers(g.orders.find((o) => o.id === id))
  play('the_box', sf)
  assert.equal(g.orders.length, 0)
  g.stop = ''
  g.possession(1, guard)
  assert.deepEqual(affected('the_box'), [sf, scorer])
  play('paint_bullies')
  play('chauffeur', sg)
  g.possession(1, guard)
  assert.deepEqual(affected('paint_bullies'), [pf, center])
  assert.deepEqual(affected('chauffeur'), [sg, guard])
  play('interim_point_guard', pg)
  g.possession(1, guard)
  assert(g.order('the_box'))
  g.clock = 0
  g.deadBall(0, pg)
  assert.deepEqual(g.orders.map((o) => o.id), ['paint_bullies', 'chauffeur'])
  g.begin()
  g.resumeTrip()
  play('weak_link', sf, scorer)
  g.possession(0, pg)
  assert.deepEqual(affected('weak_link'), [sf, scorer])
  play('reset')
  g.possession(1, guard)
  assert(!g.order('weak_link'))
  assert(!g.order('chauffeur'))
  play('switch_on', pg, sg)
  g.swap(sg, g.reserves[0][0])
  assert.equal(g.queue.length, 0)
  assert(!g.order('chauffeur'))
  assert(g.order('paint_bullies'))
}
function season(branch, loss = false) {
  c.start(0, true)
  go('mode-hardcore')
  go('committeam')
  c.current.seed = 81725
  c.current.route = eventRoute(c.current.seed, 0)
  go('coach-ike_joel')
  go('draft-1')
  go('fill')
  reload()
  for (let n = 0; n < 18; n++) {
    let r = c.current
    const id = choices(r)[branch]
    seen.add(id)
    go('stop-' + id)
    if (!visit(r)) {
      assert.equal(r.pending, id)
      go('stop-' + choices(r)[1 - branch])
      assert.equal(r.pending, id)
    }
    if (c.page === 'removal') {
      const before = r.deck.slice()
      go('cut-1')
      go('cancelcut')
      assert.deepEqual(r.deck, before)
      go('cut-1')
      go('remove')
      before.splice(1, 1)
      assert.deepEqual(r.deck, before)
    } else if (id === 'workshop') {
      const prev = r.deck[0]
      go('edit-0')
      assert.equal(resolveStop(r, id, 0, 'reset'), false)
      const target = Object.keys(catalog.cards).find(
        (k) => catalog.cards[k].kind === catalog.cards[prev].kind && k !== prev,
      )
      go('install-' + target)
      assert.equal(r.deck[0], target)
    } else if (!visit(r)) go('take-0')
    assert.equal(visit(r).id, id)
    assert(!resolveStop(r, id, 0))
    reload()
    r = c.current
    if (visit(r).notice) {
      assert.equal(c.page, 'notice')
      go('continue')
    }
    if (id === 'trial') {
      const rec = visit(r)
      assert.deepEqual(rec.shots, trial(r, rec.player).shots)
      assert.equal(
        r.roster[0].skill,
        Math.min(99, rec.player.skill + (rec.shots.filter(Boolean).length >= 3 ? 4 : 1)),
      )
      go('continue')
    }
    if (id === 'conditioning') {
      assert.equal(visit(r).replay, true)
      go('continue')
    }
    go('play')
    assert.equal(new Set(game.players.map((p) => p.look)).size, game.players.length)
    assert.equal(r.bracket.length, 2 ** (6 - Math.max(r.round, [3, 2, 0][r.act])))
    assert.equal(game.hand.length, id === 'draw' ? 7 : id === 'locker' ? 6 : 5)
    if (id === 'locker') assert(r.tendencies.includes(visit(r).earned))
    assert.deepEqual([...game.pile, ...game.hand].sort(), r.deck.slice().sort())
    const before = r.roster[0].skill
    assert.equal(game.home[0].skill, Math.min(99, before + (id === 'workout' ? 5 : id === 'spotlight' ? 10 : 0)) -
      (r.prep?.injury === game.home[0].id ? 6 : 0))
    game.score = loss ? [40, 41] : [41, 40]
    c.finish(game)
    c.finish(game)
    assert.equal(r.results.length, n + 1)
    assert.equal(r.roster[0].skill, before)
    assert(!r.prep)
    reload()
    if (loss && n === 0) {
      assert.equal(c.current.outcome, 'Eliminated')
      return
    }
    if (c.current.reward) {
      if (!branch) {
        const active = new Campaign(ui).profile
        assert.deepEqual(active.cards, [])
        assert.deepEqual(active.coaches, ['ike_joel'])
        assert(!active.pendingUnlocks)
        assert(c.current.reward.offers.every((id) => cardAvailable(id, active)))
      }
      const kinds = c.current.reward.offers.map((id) => catalog.cards[id].kind)
      assert(kinds.every((kind, i) => rewardGroups[i].includes(kind)))
      assert.equal(!!c.current.reward.earned, n % 6 === 5)
      if (c.current.reward.earned) assert(!['stage_fright', 'locker_room_issues'].includes(c.current.reward.earned))
      assert.equal(c.page, 'map')
      const before = c.current.deck.slice()
      const card = c.current.reward.offers[1]
      go('reward-1')
      assert.deepEqual(c.current.deck, before)
      go('spoils')
      assert.equal(c.page, 'reward')
      go('reward-1')
      assert.deepEqual(c.current.deck, [...before, card])
    }
    while (c.current.event) {
      if (c.current.event === 'camp') go('drill')
      else {
        if (c.current.event === 'tryouts') {
          go('film-0')
          assert.equal(c.page, 'film')
          go('hub')
        }
        go('offer-' + (c.current.picks?.length || 0))
        if (c.page === 'subpage') go('change-5')
      }
      reload()
    }
    assert(c.current.roster.length <= 10 && c.current.deck.length <= 27)
    assert.equal(new Set(c.current.roster.map((p) => p.id)).size, c.current.roster.length)
  }
  assert.equal(c.current.outcome, 'Champions')
  assert.equal(c.current.deck.length, 27 - Object.values(c.current.journal).filter((rec) => rec.removed).length)
  assert.equal(c.current.roster.length, 10)
  assert.equal(c.profile.career.coaches.ike_joel.trophies, (branch + 1) * 3)
  assert.equal(c.profile.career.coaches.ike_joel.titles, branch + 1)
  assert.equal(c.profile.career.champions.length, branch + 1)
  assert.deepEqual(c.profile.career.champions.at(-1).deck, c.current.deck)
  assert.equal(c.profile.cards.length, 3)
}
season(0)
{
  const postGame = new Campaign(ui)
  let acknowledge
  ui.unlocks = (items, done) => {
    assert(items.includes('Coach · Kyro Austin'))
    assert(items.includes('Deck · Run and Gun'))
    assert(items.includes('Card · Draw It Up'))
    assert(items.includes('Challenge modifiers'))
    assert.equal(items.length, new Set(items).size)
    acknowledge = done
  }
  postGame.menu()
  assert(!acknowledge)
  postGame.presentUnlocks()
  assert(acknowledge)
  acknowledge()
  assert(!new Campaign(ui).profile.pendingUnlocks)
  delete ui.unlocks
  delete c.profile.pendingUnlocks
}
season(1)
season(1, true)
assert.equal(seen.size, 12)
c.start(0, true)
go('modifier-exchanges')
go('modifier-timeouts')
go('mode-normal')
go('committeam')
go('loadout-alternate')
go('coach-ike_joel')
assert.deepEqual(c.current.deck, starterDeck('ike_joel', true))
go('fill')
reload()
c.current.seed = 2
stageStop('conditioning')
go('continue')
go('play')
assert.equal(game.swaps, 1)
assert.equal(game.left, 2)
assert(game.exchange(0))
assert(!game.exchange(0))
for (const side of [0, 1]) {
  for (const turnover of [false, true]) {
    const g = new Game()
    g.begin()
    g.possession(side, (side ? g.away : g.home)[0])
    const p = (turnover ? g.defending : g.attacking)[4]
    Object.assign(p, { x: 12, z: 2 })
    g.energy = 1
    g.queue.push({ id: 'paint_bullies', life: 10, targets: [] })
    g.fly('rebound', { x: p.x, z: p.z, y: 2 }, 0.6, 0.58)
    g.age = 0.6
    g.flightStep()
    assert.equal(g.holder, p)
    assert.equal(p.boards, 1)
    assert.equal(g.trip, turnover ? 2 : 1)
    assert.equal(g.shotClock, turnover ? 24 : 14)
    assert.equal(g.energy, turnover ? 3 : 1)
    assert.equal(g.queue.length, turnover ? 0 : 1)
  }
}
console.log(
  'Both routes across 18 fixtures, trials, reloads, rewards, roster limits, card removal, elimination and rebounds passed. Match scores staged.',
)
c.start(0, true)
go('mode-normal')
go('logo-19')
go('color-13')
reload()
assert.equal(c.page, 'identity')
go('committeam')
go('coach-ike_joel')
go('fill')
c.current.seed = 2
stageStop('conditioning')
go('continue')
go('play')
const kits = game.kits
assert.equal(kits[0].name, 'Aces')
assert.equal(kits[0].hex, palette[13][1])
game.score = [20, 26]
c.finish(game)
reload()
assert.equal(c.current.round, 0)
assert(!c.current.outcome)
go('play')
assert.deepEqual(game.kits, kits)
c.current.round = 5
stageStop('workout')
const fixed = structuredClone(c.current)
let lastSeed
for (let attempt = 0; attempt < 3; attempt++) {
  go('play')
  assert.equal(game.home[0].skill, fixed.roster[0].skill + 5)
  assert.notEqual(game.seed, lastSeed)
  lastSeed = game.seed
  game.score = [30, 40]
  c.finish(game)
  reload()
  for (const field of ['deck', 'roster', 'journal', 'prep', 'bracket', 'round'])
    assert.deepEqual(c.current[field], fixed[field])
  assert(!c.current.outcome && !c.current.reward)
}
go('play')
game.score = [35, 29]
c.finish(game)
assert.equal(c.current.rematches, 0)
assert.equal(c.current.tendencies.length, 1)
go('spoils')
go('skip')
assert.equal(c.current.act, 1)
assert(!c.current.prep)
console.log('Normal rematches preserve opponent, event and rewards through three losses and a win.')
const slotZero = slots.get('playbook.season.v1.0')
assert(c.profile.coaches.includes('kyro_austin'))
c.profiles()
go('profile-1')
assert.deepEqual(new Campaign(ui).profile.coaches, ['ike_joel'])
go('new')
go('modifier-timeouts')
assert.deepEqual(c.current.modifiers, [])
go('mode-normal')
go('committeam')
go('loadout-alternate')
assert.equal(c.alternate, false)
go('preview-kyro_austin')
go('coach-kyro_austin')
assert.equal(c.preview, 'ike_joel')
assert(!c.current.coach)
go('coach-ike_joel')
go('fill')
c.current.seed = 2
stageStop('conditioning')
go('continue')
go('play')
game.home[0].boards = 10
game.home[0].pts = 21
game.maxDeficit = 12
Object.assign(game.home[0].stats, { three: 5, steals: 2, assists: 8 })
game.reserves[0][0].stats.steals = 1
assert(game.play(game.hand.indexOf('zone_3_2')))
game.d = 'zone_3_2'
game.score = [32, 28]
c.finish(game)
const savedProfile = new Campaign(ui).profile
assert.equal(savedProfile.career.comeback, 12)
assert(!savedProfile.pendingUnlocks)
assert.deepEqual(savedProfile.career.scorer, { name: game.home[0].name, points: 21 })
assert.equal(savedProfile.career.calls.zone_3_2, 1)
assert.deepEqual(savedProfile.archetypes, [])
assert.deepEqual(c.current.qualified.archetypes, Object.keys(playerChallenges))
assert.deepEqual(savedProfile.coaches, ['ike_joel'])
reload()
assert.deepEqual(c.current.qualified.coaches, ['jozef_seweryn', 'terance_caelan'])
const hybrids = new Set()
for (let seed = 1; seed <= 100; seed++) {
  for (let i = 0; i < 14; i++) {
    assert(!playerChallenges[candidate(seed, i).specialty])
    const p = candidate(seed, i, 0, Object.keys(playerChallenges))
    if (playerChallenges[p.specialty]) {
      assert(playerChallenges[p.specialty][3].includes(p.role))
      hybrids.add(p.specialty)
    }
  }
}
assert.equal(hybrids.size, 3)
console.log('Ten decks, challenge limits, gated rewards, lab, draft archetypes and career records passed.')
assert.deepEqual(c.profile.coaches, ['ike_joel'])
const beforeAdd = c.current.deck.slice()
const addition = c.current.reward.offers[0]
go('spoils')
c.exit()
assert.equal(c.page, 'map')
assert.deepEqual(c.current.deck, beforeAdd)
go('spoils')
go('reward-0')
assert.deepEqual(c.current.deck, [...beforeAdd, addition])
assert.equal(c.current.round, 1)
go('drill')
stageStop('mystery')
const surprise = structuredClone(visit(c.current))
reload()
assert.deepEqual(visit(c.current), surprise)
go('play')
game.d = 'pressure_man_press'
game.score = [29, 30]
c.finish(game)
assert(!c.profile.coaches.includes('harley_ramsey'))
go('play')
assert.deepEqual(visit(c.current), surprise)
game.d = 'pressure_man_press'
game.score = [30, 29]
c.finish(game)
assert(c.current.qualified.coaches.includes('harley_ramsey'))
assert(!c.profile.coaches.includes('harley_ramsey'))
go('new')
assert(c.current.reward)
confirmAction()
assert.deepEqual(new Campaign(ui).profile.coaches, ['ike_joel'])
assert.deepEqual(c.current.archetypes, [])
assert(!c.profile.pendingUnlocks)
c.profiles()
go('profile-2')
assert.deepEqual(c.profile.coaches, ['ike_joel'])
assert.deepEqual(c.profile.archetypes, [])
assert.equal(c.profile.career.wins, 0)
c.start(2, true)
go('mode-hardcore')
go('committeam')
go('coach-ike_joel')
go('fill')
c.current.seed = 2
stageStop('conditioning')
go('continue')
go('play')
game.d = 'zone_3_2'
Object.assign(game.home[0].stats, { three: 5, steals: 3, assists: 8 })
game.score = [31, 28]
c.finish(game)
reload()
assert.deepEqual(c.profile.coaches, ['ike_joel'])
assert.deepEqual(c.profile.archetypes, [])
assert(!c.profile.pendingUnlocks)
go('spoils')
go('skip')
go('drill')
stageStop('mystery')
go('play')
game.score = [27, 30]
c.finish(game)
assert.equal(c.current.outcome, 'Eliminated')
const completed = new Campaign(ui).profile
assert.deepEqual(completed.coaches, ['ike_joel', 'terance_caelan'])
assert.deepEqual(completed.archetypes, Object.keys(playerChallenges))
assert.deepEqual(completed.pendingUnlocks, ['Coach · Terance Caelan', ...completed.archetypes.map((s) => 'Player · ' + s)])
console.log('Unlocks stay out of active runs, survive reloads and are awarded after championship or elimination.')
c.profiles()
go('profile-0')
assert(c.profile.coaches.includes('kyro_austin'))
assert.equal(slots.get('playbook.season.v1.0'), slotZero)
const events = new Set()
for (let seed = 1; seed <= 100; seed++) {
  const r = { seed, act: 0, round: 1, route: [[], ['mystery', 'trial']], roster: [{ id: 'pg', name: 'Sam', skill: 70 }], tendencies: [] }
  assert(resolveStop(r, 'mystery'))
  const event = visit(r)
  events.add(event.event)
  assert(!resolveStop(r, 'mystery'))
  if (event.earned) assert(r.tendencies.includes(event.earned))
  if (r.prep?.injury) {
    assert.equal(new Game(undefined, r).home[0].skill, 64)
    assert.equal(r.roster[0].skill, 70)
  }
  for (const act of [0, 1]) {
    r.act = act
    r.round = 5
    assert(['glue', 'game_time', 'steady_nerves', 'winning_culture'].includes(gainTendency(r, true)))
  }
}
assert.equal(events.size, 6)
console.log('Profile isolation, unlocks, direct card additions, mysteries and positive titles passed.')
for (let logo = 0; logo < clubs.length; logo++)
  for (let color = 0; color < palette.length; color++) {
    const r = { seed: 810, brand: { logo, color } }
    const other = visitor(r, 'Copper State')
    assert.notEqual(other.name, homeTeam(r).name)
    assert.notEqual(other.hex, homeTeam(r).hex)
    assert.deepEqual(other, visitor(r, 'Copper State'))
  }
function active() {
  const g = new Game()
  g.begin()
  g.tipWinner = 0
  g.possession(0, g.home[0])
  return g
}
for (const roll of [0, 0.99]) {
  const g = active()
  const shooter = g.home[1]
  g.hand = ['green_light']
  assert(g.play(0, [shooter]))
  for (let i = 0; i < 5; i++) g.possession(0, shooter)
  g.q = 2
  g.expireOrders(true)
  assert(g.order('green_light'))
  g.rng = () => roll
  for (const [player, range, gap] of [[shooter, 2, 3], [g.home[2], 7.5, 3], [shooter, 7.5, 1], [shooter, 7.5, 3]]) {
    g.possession(0, player)
    Object.assign(player, { x: g.hoop.x - range, z: 0 })
    g.gap = () => gap
    assert(g.order('green_light'))
    g.shoot()
  }
  assert(!g.order('green_light'))
  assert(!new Game().order('green_light'))
}
{
  const g = active()
  const [guard, wing, big] = g.home
  g.hand = ['backdoor', 'box_out', 'safe_hands']
  assert(g.play(0, [wing]))
  assert(g.play(0, [big, g.away[4]]))
  assert(g.play(0, [guard]))
  assert(!g.orders.length)
  g.possession(1, g.away[0])
  assert.equal(g.orders.find((o) => o.id === 'backdoor').life, 1)
  assert.equal(g.orders.find((o) => o.id === 'box_out').life, 3)
  g.possession(0, guard)
  g.rng = () => 0.99
  g.decision()
  assert.equal(g.stage, 'slash')
  assert.equal(g.cutter, wing)
  g.timeout()
  g.deadBall(1, g.away[0])
  assert(!g.order('safe_hands'))
  g.begin()
  g.resumeTrip()
  g.possession(0, guard)
  assert(!g.order('backdoor'))
  g.possession(1, g.away[0])
  assert(!g.order('backdoor'))
  assert(g.order('box_out'))
}
// Test the other supported expiry settings without changing the catalog.
for (const duration of [
  { type: 'possessions', amount: 2 },
  { type: 'half' },
  { type: 'conditional', condition: 'until_target_scores' },
  { type: 'conditional', condition: 'until_team_scores' },
  { type: 'conditional', condition: 'until_opponent_scores' },
]) {
  const g = active()
  const p = g.home[1]
  const id = 'safe_hands'
  g.hand = [id]
  assert(g.play(0, [p]))
  Object.assign(g.queue[0], { duration, life: duration.amount ?? Infinity })
  g.possession(1, g.away[0])
  g.q = 2
  g.possession(0, g.home[0])
  assert(g.order(id))
  p.pts++
  g.points(1, 2)
  g.points(0, 1)
  g.q = 3
  g.possession(1, g.away[0])
  assert(!g.order(id))
}
// A defensive board can trigger a timeout, but the huddle waits for the catch and landing.
for (const caller of ['home', 'away']) {
  for (const offensive of [false, true]) {
    const g = active()
    if (caller === 'home') assert(g.timeout())
    else g.points(0, 6)
    const p = (offensive ? g.home : g.away)[4]
    Object.assign(p, { x: 12, z: 2 })
    g.fly('rebound', { x: 12, z: 2, y: 2.42 }, 0.6, 0.58)
    for (let tick = 0; tick < 80 && g.stage === 'rebound'; tick++) g.step(1 / 120)
    assert.equal(g.holder, p)
    assert.equal(p.boards, 1)
    assert(!g.stop && p.jump > 0)
    if (offensive) {
      assert.equal(g.stage, 'read')
      assert.equal(g.shotClock, 14)
      assert.equal(!!g.requested, caller === 'home')
      continue
    }
    assert.equal(g.stage, 'landing')
    assert(!g.timeout())
    const clock = g.clock
    for (let tick = 0; tick < 48 && !g.stop; tick++) g.step(1 / 120)
    assert.equal(g.stage, 'timeout')
    assert.equal(g.clock, clock)
    assert.equal(p.jump, 0)
    assert.equal(g.awayLeft, caller === 'home' ? 4 : 3)
    assert.equal(g.left, caller === 'home' ? 3 : 4)
    assert.equal(g.restart.owner, p)
    g.begin()
    g.step(1 / 120)
    assert.equal(g.side, 1)
    assert.equal(g.trip, 2)
    assert.equal(p.boards, 1)
  }
}
console.log('Rebound landings, both timeout callers and offensive continuations passed.')
// The same three-shot sequence on both ends. Only a missed last shot goes live.
for (const side of [0, 1]) {
  for (const finalMake of [false, true]) {
    const g = active()
    const shooter = (side ? g.away : g.home)[1]
    g.possession(side, shooter)
    g.shooter = shooter
    g.pendingShots = 3
    g.ball = { x: g.dir * 12.425, y: 3.05, z: 0 }
    assert(afterShot(g))
    const f = g.interruption
    const rolls = [0.99, 0, finalMake ? 0 : 0.99]
    g.rng = () => rolls[f.attempt - 1]
    let collected = 0, bounced = 0, inbound = false, floor = false
    for (let i = 0; i < 2400; i++) {
      const before = { ...g.ball }
      if (g.stage === 'rebound' || g.stage === 'advance') break
      const caught = f.collected, passed = f.bounced
      g.step(1 / 120)
      assert.equal(g.clock, 90)
      const b = g.ball
      assert(b.y >= 0.15)
      assert(Math.hypot(b.x - before.x, b.y - before.y, b.z - before.z) < 0.18, g.stage)
      if (!caught && f.collected) {
        assert(Math.hypot(b.x - f.ref.x, b.z - f.ref.z) < 0.5)
        collected++
      }
      if (g.stage === 'deliver' && !passed && f.bounced) {
        assert(b.y < 0.24)
        bounced++
      }
      if (g.stage === 'gather' && b.y < 0.2) floor = true
      if (g.stage === 'inbound') {
        assert(Math.abs(g.interruption.player.x) > 14)
        inbound = true
      }
    }
    assert.equal(collected, 3)
    assert.equal(bounced, 3)
    assert.equal(inbound, finalMake)
    assert.equal(floor, finalMake)
    assert.equal(g.stage, finalMake ? 'advance' : 'rebound')
    assert.equal(shooter.stats.fta, 3)
    assert.equal(shooter.stats.ft, finalMake ? 2 : 1)
  }
}
function forceContact(g, side, stage = 'read') {
  g.side = side
  g.holder = g.attacking[0]
  const { x, z } = g.holder
  Object.assign(g.defending[0], { x, z })
  g.rng = () => 0
  g.set(stage)
}
for (const side of [0, 1]) {
  for (const [q, limit, late] of [
    [1, 4, 15],
    [5, 3, 18],
  ]) {
    const g = active()
    g.q = q
    g.clock = late + 1
    for (let n = 1; n <= limit + 1; n++) {
      forceContact(g, side)
      assert(reachIn(g))
      assert.equal(g.interruption.count, n > limit ? 2 : 0)
      assert.equal(inBonus(g, side), n >= limit)
      assert.equal(inBonus(g, 1 - side), false)
      if (n === limit) g.clock = late
    }
    g.interruption = null
    g.clock = 0
    g.deadBall(0, g.home[0])
    assert.equal(g.q, q + 1)
    assert.deepEqual(g.fouls, [0, 0])
    assert(!inBonus(g, side))
    g.clock = late + 0.01
    forceContact(g, side)
    assert(reachIn(g))
    g.clock = late
    assert(!inBonus(g, side))
    forceContact(g, side)
    assert(reachIn(g))
    assert.equal(g.interruption.count, 0)
    assert(inBonus(g, side))
    forceContact(g, side)
    assert(reachIn(g))
    assert.equal(g.interruption.count, 2)
    assert.equal(g.interruption.side, side)
  }
  const g = active()
  g.clock = 10
  forceContact(g, side, 'drive')
  assert(reachIn(g))
  assert.deepEqual(g.fouls, [0, 0])
  assert.equal(g.interruption.count, 0)
  assert.equal(g.interruption.side, 1 - side)
  for (const [made, arc, shots] of [
    [false, false, 2],
    [true, true, 1],
    [false, true, 3],
  ]) {
    forceContact(g, side)
    g.shooter = g.holder
    g.made = made
    shootingContact(g, arc)
    assert.equal(g.pendingShots, shots)
    assert(inBonus(g, side))
    assert(!inBonus(g, 1 - side))
  }
}
console.log('Bonus thresholds, period resets, late fouls, shooting fouls and charges passed on both ends.')
{
  const g = active()
  const reserve = g.reserves[0][0]
  const look = reserve.look
  assert(g.sub(0, 10))
  assert(!g.sub(1, 10))
  g.inbound = 'baseline'
  g.deadBall(1, g.away[1])
  assert.equal(g.pendingSubs.size, 1)
  g.interruption = null
  g.inbound = 'sideline'
  g.deadBall(0, g.home[1])
  assert.equal(g.pendingSubs.size, 0)
  assert.equal(g.home[0].look, look)
  g.sub(1, 11)
  g.cancelSub(1)
  assert.equal(g.pendingSubs.size, 0)
}
{
  const g = active()
  g.shooter = g.home[0]
  const shooter = g.shooter.look,
    enter = g.players[11].look
  g.pendingShots = 2
  g.sub(0, 10)
  g.sub(1, 11)
  assert(afterShot(g))
  const attempts = []
  for (let i = 0; i < 2400 && g.interruption; i++) {
    g.step(1 / 120)
    if (g.stage === 'stripe' && !attempts.includes(g.interruption.attempt)) {
      attempts.push(g.interruption.attempt)
      assert.equal(g.pendingSubs.size, 3 - g.interruption.attempt)
      assert.equal(g.shooter.look, shooter)
    }
  }
  assert.deepEqual(attempts, [1, 2])
  assert.equal(g.home[1].look, enter)
  assert.equal(g.pendingSubs.size, 1)
}
{
  const g = active()
  g.points(0, 3)
  g.points(0, 3)
  g.sub(2, 11)
  g.deadBall(1, g.away[1])
  assert(g.awayTimeout && g.stop)
  assert.equal(g.awayLeft, 3)
  assert.equal(g.left, 4)
  assert.equal(g.pendingSubs.size, 0)
  assert(g.sub(0, 10))
  g.begin()
  g.step(0.1)
  assert(!g.wantsTimeout(1))
  g.awayLeft = 0
  g.trip += 5
  assert(!g.wantsTimeout(1))
}
{
  const g = active()
  g.clock = 0
  g.timeout()
  g.deadBall(1, g.away[0])
  assert.equal(g.breakTitle, 'End of Q1')
  assert.equal(g.left, 4)
  assert.equal(g.swaps, 3)
  assert.equal(g.energy, 3)
  assert.equal(g.stop, 'Continue')
  assert(g.sub(2, 11))
  const scheme = g.hand.findIndex((id) => ['offense', 'defense'].includes(catalog.cards[id].kind))
  assert(g.play(scheme))
  g.step(4)
  assert.equal(g.huddle, 1)
  g.begin()
  g.step(4)
  assert.equal(g.stage, 'lineup')
  g.awayLeft = g.left = 1
  g.clock = 0
  g.deadBall(0, g.home[1])
  assert.equal(g.breakTitle, 'Halftime')
  assert.equal(g.left, 4)
  assert.equal(g.awayLeft, 4)
}
let breaks = 0,
  timeouts = 0
for (let seed = 0; seed < 6; seed++) {
  const g = new Game(undefined, {}, 19 + seed)
  g.begin()
  for (let i = 0; i < 120 * 900 && !g.final; i++) {
    g.step(1 / 120)
    if (g.stop) {
      if (g.breakTitle) breaks++
      else if (g.awayTimeout) timeouts++
      assert(g.awayLeft >= 0 && g.left === 4)
      g.begin()
    }
  }
  assert(g.final)
  for (const side of [0, 1]) {
    const team = g.players.filter((p) => p.team === side)
    assert.equal(
      team.reduce((sum, p) => sum + p.pts, 0),
      g.score[side],
    )
    for (const p of team) {
      const s = p.stats
      assert.equal(p.pts, s.fg * 2 + s.three + s.ft)
      assert(s.fg <= s.fga && s.ft <= s.fta && s.three <= s.threeA && s.threeA <= s.fga)
    }
  }
  assert.deepEqual(
    g.score,
    [0, 1].map((i) => g.periodScores.reduce((sum, row) => sum + row[i], 0)),
  )
}
console.log({ fullGames: 6, breaks, timeouts })
assert(breaks >= 18 && timeouts > 0)

// Follow real drives through the rim, including misses and contact.
const finishes = new Set()
for (const seed of [1, 5, 16, 21, 23]) {
  const g = new Game(undefined, {}, seed)
  g.o = seed % 2 ? 'space_and_pace' : 'pick_and_roll'
  for (let i = 0; i < 108000 && !g.final; i++) {
    if (g.stop) g.begin()
    g.step(1 / 120)
    if (!g.dunk) continue
    const { rim, p } = g.dunk
    assert(Number.isFinite(p.jump) && p.jump >= 0)
    if (g.stage === 'load') {
      const r = Math.hypot(g.ball.x - rim, g.ball.z)
      assert(Math.hypot(r - 0.242, g.ball.y - 3.05) > 0.197, 'Ball intersects iron on the way up')
    }
    if (g.stage === 'shot') {
      assert.equal(g.value, 2)
      assert(g.flight.start.y > 3.25)
      finishes.add(g.made ? 'made' : 'miss')
      finishes.add(g.side)
      if (g.pendingShots) finishes.add('foul')
    }
  }
  assert(g.final)
}
assert.deepEqual(finishes, new Set(['made', 'miss', 'foul', 0, 1]))
console.log('Dunks on both ends, misses, foul shots and rim clearance passed.')
