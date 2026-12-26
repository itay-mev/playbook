import assert from 'node:assert/strict'
import { Campaign } from './campaign.js'
import { Game, catalog } from './game.js'
import { choices, visit, resolveStop, trial } from './journey.js'

let game
const slots = new Map()
globalThis.localStorage = { setItem: (k, v) => slots.set(k, v), getItem: (k) => slots.get(k) }
globalThis.document = { querySelector: () => ({}) }
const ui = {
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
function season(branch, loss = false) {
  c.start(0)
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
    assert.equal(game.hand.length, id === 'draw' ? 7 : 5)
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
    if (loss && n === 3) {
      assert.equal(c.current.outcome, 'Eliminated')
      return
    }
    if (c.current.reward) {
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
assert.equal(seen.size, 6)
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
go('mode-tour')
go('coach-ike_joel')
go('fill')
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
console.log('Tour rematches preserve opponent, event and rewards through three losses and a win.')
