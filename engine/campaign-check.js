import { visitor, homeTeam, palette, clubs } from './teams.js'
import { afterShot, inBonus, reachIn, shootingContact } from './officials.js'
let confirmAction
import assert from 'node:assert/strict'
import { Campaign, cardOffers } from './campaign.js'
import { Game, catalog } from './game.js'
import { choices, visit, resolveStop, trial } from './journey.js'

let game
const slots = new Map()
globalThis.localStorage = {
  removeItem: (k) => slots.delete(k),
  setItem: (k, v) => slots.set(k, v),
  getItem: (k) => slots.get(k),
}
globalThis.document = { querySelector: () => ({}) }
const ui = {
  confirm: (_, ok) => {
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
  go('slot-0')
  assert.equal(JSON.stringify(c.current), snapshot)
}
const seen = new Set()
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
  const eligible = Object.entries(catalog.cards).filter(([id]) => !r.deck.includes(id))
  const counts = ['assignment', 'adjustment', 'scheme'].map((slot) =>
    eligible.filter(([, card]) => (['offense', 'defense'].includes(card.kind) ? 'scheme' : card.kind) === slot).length,
  )
  assert.deepEqual(offered.map((ids) => ids.size), counts.map((n) => Math.min(n, 6)))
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
  assert(g.order('chauffeur'))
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
  c.current.seed = 81725 + branch
  go('coach-kyro_austin')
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
    if (id === 'workshop') {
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
    if (id === 'trial') {
      const rec = visit(r)
      assert.deepEqual(rec.shots, trial(r, rec.player).shots)
      assert.equal(
        r.roster[0].skill,
        Math.min(99, rec.player.skill + (rec.shots.filter(Boolean).length >= 3 ? 4 : 1)),
      )
      go('continue')
    }
    go('play')
    assert.equal(new Set(game.players.map((p) => p.look)).size, game.players.length)
    assert.equal(r.bracket.length, 2 ** (6 - Math.max(r.round, [3, 2, 0][r.act])))
    assert.equal(game.hand.length, id === 'draw' ? 7 : id === 'locker' ? 6 : 5)
    if (id === 'locker') assert(r.tendencies.includes(visit(r).earned))
    assert.deepEqual([...game.pile, ...game.hand].sort(), r.deck.slice().sort())
    if (id === 'film') assert(game.hand.includes(r.deck[0]))
    const before = r.roster[0].skill
    assert.equal(game.home[0].skill, Math.min(99, before + (id === 'workout' ? 5 : 0)))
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
      const kinds = c.current.reward.offers.map((id) => catalog.cards[id].kind)
      assert.deepEqual(kinds.slice(0, 2), ['assignment', 'adjustment'])
      assert(['offense', 'defense'].includes(kinds[2]))
      assert.equal(!!c.current.reward.earned, n % 6 === 5)
      go('reward-1')
      if (c.current.reward) go('swap-3')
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
    assert(c.current.roster.length <= 10 && c.current.deck.length <= 20)
    assert.equal(new Set(c.current.roster.map((p) => p.id)).size, c.current.roster.length)
  }
  assert.equal(c.current.outcome, 'Champions')
  assert.equal(c.current.deck.length, 20)
  assert.equal(c.current.roster.length, 10)
}
season(0)
season(1)
season(1, true)
assert.equal(seen.size, 7)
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
  'Both routes across all 18 fixtures, trials, reloads, rewards, roster and deck caps, elimination and both ends of rebounds passed. Match scores staged.',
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
go('stop-film')
go('take-0')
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
go('stop-workout')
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
go('skip')
assert.equal(c.current.act, 1)
assert(!c.current.prep)
console.log('Normal rematches preserve opponent, event and rewards through three losses and a win.')
const slotZero = slots.get('playbook.season.v1.0')
c.start(1, true)
c.menu()
go('delete-1')
assert(slots.has('playbook.season.v1.1'))
confirmAction()
assert(!slots.has('playbook.season.v1.1'))
assert.equal(slots.get('playbook.season.v1.0'), slotZero)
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
{
  const g = active()
  const [guard, wing, big] = g.home
  g.hand = ['backdoor', 'box_out', 'safe_hands']
  assert(g.play(0, [wing]))
  assert(g.play(0, [big, g.away[4]]))
  assert(g.play(0, [guard]))
  assert(!g.orders.length)
  g.possession(1, g.away[0])
  assert.equal(g.orders.find((o) => o.id === 'backdoor').life, 2)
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
  assert(g.order('backdoor'))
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
