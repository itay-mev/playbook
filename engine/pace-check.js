import { Game } from './game.js'
import assert from 'node:assert/strict'
const n = Number(process.argv[2] || 60)
for (const side of [0, 1]) {
  const counts = {
    points: 0,
    trips: 0,
    attempts: 0,
    made: 0,
    paint: 0,
    threes: 0,
    center: 0,
    fakes: 0,
    cuts: 0,
  }
  for (let i = 0; i < n; i++) {
    const g = new Game(
      'ike_joel',
      {
        offense: side ? 'space_and_pace' : 'motion',
        defense: ['pressure_man', 'pressure_man_press', 'zone_2_3', 'sagging_man'][i % 4],
      },
      9271 + i * 401,
    )
    g.o = side ? 'motion' : 'space_and_pace'
    g.d = g.rivalCover
    g.begin()
    let last = '',
      trip = 0
    for (let t = 0; t < 110000 && !g.final; t++) {
      if (g.stop) g.begin()
      g.step(1 / 120)
      if (g.side === side) {
        if (g.trip !== trip) {
          counts.trips++
          trip = g.trip
        }
        if (g.stage !== last) {
          if (g.stage === 'fake') counts.fakes++
          if (g.stage === 'slash') counts.cuts++
          if (g.stage === 'shot') {
            counts.attempts++
            counts.made += Number(g.made)
            counts.paint += Number(Math.hypot(g.shooter.x - g.hoop.x, g.shooter.z) < 3)
            counts.threes += Number(g.value === 3)
            counts.center += Number(g.shooter === g.attacking[4])
          }
        }
      }
      last = g.stage
    }
    assert(g.final)
    counts.points += g.score[side]
  }
  console.log(side, n, counts, 'PPP', counts.points / counts.trips)
}
