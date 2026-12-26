import assert from 'node:assert/strict'
import { Game, catalog } from './game.js'

// Only follow the ball handler or intended receiver through live movement.
// A shot gather, fake, whistle or change of player ends the measurement.
const live = new Set(['pass', 'read', 'outlet', 'advance', 'slash', 'drive', 'screen'])
const schemes = Object.keys(catalog.cards).filter((k) => catalog.cards[k].kind === 'offense')
let longest = 0,
  passes = 0,
  attempts = 0,
  dunks = 0,
  games = 0
for (const [i, scheme] of schemes.entries()) {
  const g = new Game(undefined, {}, 386 + i)
  g.o = scheme
  g.rivalScheme = schemes[(i + 3) % schemes.length]
  let last = null,
    span = 0
  for (let tick = 0; tick < 108000 && !g.final; tick++) {
    if (g.stop) g.begin()
    g.step(1 / 120)
    if (g.stage === 'shot' && g.age === 0) {
      attempts++
      if (g.dunk) dunks++
    }
    if (g.stage === 'pass' && g.age === 0) passes++
    const p = g.stage === 'pass' ? g.flight.who : g.holder
    if (!p || !live.has(g.stage)) {
      last = null
      continue
    }
    if (last !== p) span = 0
    last = p
    span = Math.hypot(p.vx, p.vz) < 0.45 ? span + 1 : 0
    longest = Math.max(span, longest)
    assert(span < 42, scheme + ' stalled during ' + g.stage + ' in period ' + g.q)
  }
  assert(g.final)
  games++
}
assert(passes > 0 && attempts > 0 && dunks > 0)
console.log({ games, passes, attempts, dunks, longestStillSeconds: longest / 120 })
