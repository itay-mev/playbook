import assert from 'node:assert/strict'
import { Game } from './game.js'

// One call per upcoming offense. A persistent shooting order is independent.
{
  const g = new Game()
  g.stop = ''
  g.hand = ['backdoor', 'give_and_go', 'green_light']
  assert(!g.play(0, [g.away[0]]))
  assert(g.play(0, [g.home[0]]))
  assert(!g.play(0, [g.home[1]]))
  assert(g.play(1, [g.home[1]]))
  g.possession(1, g.away[0])
  assert(!g.can(0))
  g.possession(0, g.home[0])
  assert.notEqual(g.pg, g.home[0])
  assert(g.play(0, [g.home[2]]))
  g.possession(1, g.away[0])
  assert(!g.order('backdoor'))
  assert(g.order('green_light'))
  g.swap(g.home[2], g.reserves[0][0])
  assert(!g.order('give_and_go'))
}

{
  const g = new Game()
  g.stop = ''
  g.hand = ['chauffeur', 'draw_it_up', 'reset']
  assert(g.play(0, [g.home[1]]))
  g.possession(0, g.home[0])
  assert(g.play(0))
  assert.equal(g.hand.length, 3)
  assert.equal(g.queue.length, 0)
  assert(g.order('chauffeur'))
  assert(g.play(0))
  assert.equal(g.hand.length, 4)
  g.possession(1, g.away[0])
  assert(!g.order('chauffeur'))
}

{
  const g = new Game()
  g.stop = ''
  g.hand = ['the_box', 'chauffeur', 'three_and_d']
  const [a, b] = g.home
  assert(g.play(0, [a]))
  assert.equal(g.replacing('chauffeur', a), 'the_box')
  assert(!g.replacing('chauffeur', b))
  assert(g.play(0, [b]))
  g.possession(1, g.away[0])
  assert.equal(g.replacing('three_and_d', b), 'chauffeur')
  assert(g.play(0, [b, g.away[1]]))
  assert.equal(g.replacing('the_box', b), 'three_and_d')
  assert(g.order('chauffeur'))
  g.possession(1, g.away[0])
  assert(!g.order('chauffeur'))
  assert(g.order('the_box') && g.order('three_and_d'))
}

for (const q of [1, 3]) {
  const g = new Game()
  g.q = q
  g.stop = ''
  g.hand = ['crash_the_glass', 'get_back', 'crash_the_glass']
  for (const card of [...g.hand]) {
    assert(g.play(0))
    g.possession(0, g.home[0])
    assert.deepEqual(g.orders.map((o) => o.id), [card])
    g.shooter = g.home[3]
    g.fly('shot', g.hoop, 1, 1)
    g.targets()
    for (const wing of g.home.slice(1, 3)) {
      if (card === 'get_back') assert(g.dir * wing.tx < 0)
      else assert(Math.hypot(wing.tx - g.hoop.x, wing.tz) < 2)
    }
  }
}

// Exercise full possessions from the backcourt against four coverages.
const results = new Set()
for (const id of ['backdoor', 'give_and_go', 'post_up', 'alley_oop']) {
  for (let j = 0; j < 60; j++) {
    const defense = ['pressure_man', 'zone_2_3', 'pressure_man_press', 'sagging_man'][j % 4]
    const g = new Game('ike_joel', { defense }, j * 7951)
    g.stop = ''
    g.hand = [id]
    g.o = 'pick_and_roll'
    const target = g.home[Math.floor(j / 4) % 5]
    assert(g.play(0, [target]))
    g.possession(0, g.home[0])
    let lob = false
    for (let i = 0; i < 4200 && g.trip === 1 && !g.stop; i++) {
      g.step(1 / 120)
      assert(Number.isFinite(g.ball.x + g.ball.y + g.ball.z))
      if (g.stage === 'slash' && id === 'backdoor' && g.cutter === target) results.add('backdoor')
      if (id === 'give_and_go' && g.thrower === target && g.flight?.who === g.pg) results.add('return')
      if (g.stage === 'post' && g.holder === target) results.add('post')
      if (g.flight?.lob) lob = true
      if (lob && g.stage === 'load' && g.dunk?.p === target && target.jump > 0.3) results.add('catch')
      if (lob && g.stage === 'shot' && g.shooter === target) results.add(g.made ? 'make' : 'miss')
    }
    assert(g.trip > 1 || g.stop)
    if (id === 'alley_oop' && g.away.some((p) => p.stats.steals)) results.add('steal')
  }
}
for (const event of ['backdoor', 'return', 'post', 'catch', 'make', 'miss', 'steal'])
  assert(results.has(event), event)
console.log('Queued plays, coaching actions, transition decisions and 240 seeded possessions passed.')
