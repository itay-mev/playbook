import assert from 'node:assert/strict'
import { Game } from './game.js'
import { rivalHelper } from './opponents.js'

function game(defense = 'sagging_man') {
  const g = new Game('ike_joel', { defense })
  g.begin()
  g.tipWinner = 0
  g.rng = () => 0
  g.possession(0, g.home[0])
  return g
}

function shoot(g, index, range) {
  const shooter = g.home[index]
  g.possession(0, shooter)
  Object.assign(shooter, { x: g.hoop.x - range, z: 0 })
  for (const defender of g.away) defender.x = -10
  g.shoot()
  g.age = g.flight.t
  g.flightStep(0)
}

function huddle(g, kind) {
  assert(g.timeout())
  g.deadBall(0, g.home[0])
  assert.equal(g.stop, 'Continue')
  assert.equal(g.rivalAdjustment?.kind, kind)
  const active = g.rivalPlan
  g.begin()
  g.resumeTrip()
  assert.equal(g.rivalAdjustment, null)
  assert.equal(g.rivalPlan, active)
}

{
  const g = game()
  for (let i = 0; i < 3; i++) shoot(g, i, 2)
  assert.equal(g.rivalCover, 'sagging_man')
  assert.equal(g.rivalPlan, null)
  huddle(g, 'paint')
  assert.equal(g.cover, 'zone_2_3')
  huddle(g, undefined)
  assert.equal(g.cover, 'zone_2_3')
  shoot(g, 1, 7.5)
  shoot(g, 1, 7.5)
  g.clock = 0
  g.deadBall(0, g.home[0])
  assert.equal(g.rivalAdjustment.kind, 'perimeter')
  assert.equal(g.rivalCover, 'pressure_man')
  assert.equal(g.awayLeft, 4)
  g.begin()
  g.resumeTrip()
  g.possession(0, g.home[0])
  Object.assign(g.home[1], { x: g.hoop.x - 7.5, z: 0 })
  g.ball.x = g.hoop.x - 5
  g.targets()
  assert(Math.abs(g.away[1].tx - g.home[1].x) < 1)
}
{
  const g = game()
  for (let i = 0; i < 3; i++) shoot(g, 1, 5)
  huddle(g, 'double')
  assert.equal(rivalHelper(g), -1)
  const player = g.home[1]
  g.possession(0, player)
  assert.equal(rivalHelper(g), 2)
  g.targets()
  assert(Math.abs(g.away[2].tx - player.x) < 1)
  const reserve = g.reserves[0][0]
  g.swap(player, reserve)
  assert.equal(rivalHelper(g), -1)
  g.swap(g.home[3], reserve)
  g.possession(0, g.home[3])
  assert.equal(rivalHelper(g), 4)
}
{
  const g = game('pressure_man_press')
  for (let i = 0; i < 2; i++) {
    g.possession(0, g.home[0])
    const receiver = g.home[1]
    Object.assign(g.away[1], { x: receiver.x, z: receiver.z })
    g.pass(receiver)
    g.age = g.flight.t
    g.flightStep(0)
    assert.equal(g.side, 1)
  }
  huddle(g, 'trap')
  g.holder.x = -5
  assert.equal(rivalHelper(g), 1)
  g.holder.x = 5
  assert.equal(rivalHelper(g), -1)
}
{
  const g = game()
  for (let i = 0; i < 4; i++) {
    const center = g.home[4]
    g.possession(1, g.away[0])
    Object.assign(center, { x: g.hoop.x, z: 0 })
    g.fly('rebound', { ...g.hoop, y: 2 }, 0.5, 0)
    g.age = 0.5
    g.flightStep(0)
    assert.equal(g.holder, center)
  }
  huddle(g, 'crash')
  g.away[2].x = -10
  g.fly('rebound', { ...g.hoop, y: 2 }, 0.5, 0)
  g.targets()
  assert(Math.abs(g.away[2].tx - g.hoop.x) < 1)
}
{
  const g = game()
  shoot(g, 1, 7.5)
  for (let i = 0; i < 12; i++) g.possession(i % 2, g.ten[(i % 2) * 5])
  shoot(g, 1, 7.5)
  huddle(g, undefined)
}

// The opponent makes no live changes and consumes no extra timeouts.
const counts = {}
for (let i = 0; i < 12; i++) {
  const defense = ['pressure_man_press', 'zone_3_2', 'pressure_man', 'sagging_man'][i % 4]
  const g = new Game('ike_joel', { defense }, 1376 + i)
  g.o = ['space_and_pace', 'pick_and_roll', 'motion', 'isolation'][i % 4]
  let plan = null
  for (let tick = 0; !g.final && tick < 120 * 1000; tick++) {
    if (g.stop) {
      if (g.rivalPlan !== plan) {
        assert.equal(g.stage, 'timeout')
        plan = g.rivalPlan
        assert.equal(plan, g.rivalAdjustment)
        counts[plan.kind] = (counts[plan.kind] || 0) + 1
      }
      g.begin()
    }
    assert.equal(g.rivalPlan, plan)
    assert(g.awayLeft >= 0 && g.awayLeft <= 4)
    g.step(1 / 120)
  }
  assert(g.final)
}
assert(Object.keys(counts).length >= 2)
console.log('All five opponent adjustments passed. Changes over 12 full games', counts)
