import assert from 'node:assert/strict'
import { candidate, schedule } from './campaign.js'
import { Game } from './game.js'
import { choices, eventRoute, resolveStop, stops, visit } from './journey.js'

const layouts = new Set()
const ids = new Set()
for (let seed = 1; seed <= 100; seed++) {
  for (let act = 0; act < 3; act++) {
    const r = { seed, act }
    schedule(r)
    const layout = eventRoute(seed, act)
    assert.deepEqual(r.route, layout)
    layouts.add(JSON.stringify(layout))
    assert.equal(layout.length, 6)
    for (const [round, pair] of layout.entries()) {
      assert.deepEqual(choices(JSON.parse(JSON.stringify(r)), round), pair)
      assert.equal(new Set(pair).size, 2)
      assert(pair.every((id) => stops[id] && id !== 'film'))
      for (const id of pair) ids.add(id)
    }
    for (const key of ['conditioning', 'locker', 'mystery', 'trial', 'workshop']) {
      assert.equal(layout.flat().filter((id) => id === key).length, 1)
    }
    assert(layout.findIndex((pair) => pair.includes('conditioning')) < 3)
    assert.equal(['stripe', 'bench', 'spotlight'].filter((id) => layout.flat().includes(id)).length, 2)
  }
}
assert(layouts.size > 250)
assert.equal(ids.size, 11)

function sample(id) {
  const roster = Array.from({ length: 7 }, (_, i) => candidate(10, i * 2))
  const r = { seed: 10, act: 0, round: 0, roster, tendencies: [] }
  schedule(r)
  r.route[0] = [id, 'workout']
  return r
}
for (const id of ['conditioning', 'stripe', 'bench', 'spotlight']) {
  const r = sample(id)
  const base = r.roster.map((p) => p.skill)
  assert(resolveStop(r, id, 0))
  assert(!resolveStop(r, id, 0))
  assert.equal(visit(r).id, id)
  const retry = JSON.parse(JSON.stringify(r))
  for (const season of [r, retry]) {
    const g = new Game('ike_joel', season)
    assert.equal(g.hand.length, 5)
    assert.deepEqual([...g.hand, ...g.pile].sort(), g.deck.slice().sort())
    assert.equal(g.freeThrowBonus, id === 'stripe' ? 0.06 : 0)
    assert.equal(g.conditioning, id === 'conditioning' ? 1 : 0)
    for (const [i, p] of [...g.home, ...g.reserves[0]].entries()) {
      const skill = base[i] + (id === 'bench' && i >= 5 ? 3 : 0)
      assert.equal(season.roster[i].skill, skill)
      assert.equal(p.skill, skill + (id === 'spotlight' && i === 0 ? 10 : 0))
    }
  }
  r.act++
  r.prep = null
  schedule(r)
  const next = new Game('ike_joel', r)
  assert.equal(next.conditioning, 0)
  assert.equal(next.freeThrowBonus, 0)
  assert.equal(next.home[0].skill, base[0])
  assert.equal(next.reserves[0][0].skill, base[5] + (id === 'bench' ? 3 : 0))
}

const legacy = sample('trial')
delete legacy.route
legacy.pending = 'film'
legacy.deck = new Game().deck
assert(choices(legacy).includes('film'))
assert(resolveStop(legacy, 'film', 0))
const old = new Game('kyro_austin', legacy)
assert(old.hand.includes(legacy.deck[0]))
assert.deepEqual([...old.hand, ...old.pile].sort(), legacy.deck.slice().sort())
console.log(layouts.size, 'distinct maps across 300 seeded acts, event effects, retries and existing saves passed.')
