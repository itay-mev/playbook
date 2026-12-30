import assert from 'node:assert/strict'
import { Game } from './game.js'

const roster = Array.from({ length: 7 }, (_, i) => ({ id: i, skill: 70 }))
const run = { roster, tendencies: ['winning_culture'] }

// Isolate running pace from collisions, dribbling and choice of play.
function sprint(g, scheme, behind, expected) {
  g.scheme = scheme
  g.score = [0, Number(behind)]
  g.targets = () => {}
  for (const p of g.ten) {
    const z = (p.i - 4.5) * 1.4
    Object.assign(p, { x: -8, z, tx: 8, tz: z, vx: 0, vz: 0 })
  }
  for (let i = 0; i < 60; i++) g.move(1 / 120)
  for (const p of g.home) assert(Math.abs(p.vx - expected) < 1e-9)
  for (const p of g.away) assert(Math.abs(p.vx - (scheme === 'space_and_pace' ? 7.8 : 6.65)) < 1e-9)
}

const legacy = new Game(undefined, run)
sprint(legacy, 'motion', false, 6.65)
sprint(legacy, 'motion', true, 6.85)
run.conditioning = 1
const first = new Game(undefined, run)
sprint(first, 'motion', false, 6.75)
sprint(first, 'motion', true, 6.95)
roster.push({ id: 7, skill: 70 })
const next = new Game(undefined, run)
assert(next.players.every((p) => p.stamina === (p.team ? 0 : 1)))
assert(next.sub(0, next.reserves[0].at(-1).i))
assert.equal(next.home[0].id, 7)
sprint(next, 'space_and_pace', true, 8.1)
assert(roster.every((p) => p.skill === 70 && p.stamina === undefined))
run.conditioning = 0
sprint(new Game(undefined, run), 'space_and_pace', false, 7.8)
console.log('Conditioning, new recruits, Winning Culture and act reset passed.')
