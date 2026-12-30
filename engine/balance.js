import { Game, catalog } from './game.js'
import { starterDeck } from './cards.js'
import { candidate, schedule, opponent } from './campaign.js'
import { Worker, isMainThread, workerData, parentPort } from 'node:worker_threads'
import { trial } from './journey.js'
import assert from 'node:assert/strict'

export function sample(i) {
  const seed = 129 + i * 7951
  const coach = Object.keys(catalog.coaches)[i % 5]
  const r = { seed, act: i % 3, coach, deck: starterDeck(coach) }
  schedule(r)
  r.round = Math.floor(i / 3) % 6
  // For later rounds advance a seeded survivor into the opponent slot.
  if (r.round > r.bracketStart) r.bracket[1] = r.bracket[2 ** (r.round - r.bracketStart)]
  r.roster = Array.from(
    { length: 7 },
    (_, j) =>
      [candidate(seed, 2 * j, r.act), candidate(seed, 2 * j + 1, r.act)].sort((a, b) => b.skill - a.skill)[0],
  )
  return { ...r, ...opponent(r) }
}
function simulate(i, route) {
  const run = sample(i)
  const pin =
    run.coach === 'terance_caelan'
      ? 'zone_3_2'
      : run.coach === 'harley_ramsey'
        ? 'pressure_man_press'
        : 'pick_and_roll'
  if (route === 'trial')
    run.roster[0].skill += trial(run, run.roster[0]).shots.filter(Boolean).length >= 3 ? 4 : 1
  if (route === 'clinic') run.roster[0].skill += 3
  if (route === 'conditioning') run.conditioning = 1
  if (route === 'workout') run.prep = { boost: 5 }
  if (route === 'draw') run.prep = { extra: 2 }
  const g = new Game(run.coach, run, run.seed + (run.act * 6 + run.round) * 271)
  const both = ['offense', 'defense'].every((kind) => g.hand.some((id) => catalog.cards[id].kind === kind))
  for (const kind of ['offense', 'defense']) {
    const j =
      g.hand.includes(pin) && catalog.cards[pin].kind === kind
        ? g.hand.indexOf(pin)
        : g.hand.findIndex((id) => catalog.cards[id].kind === kind)
    if (j >= 0) g.play(j)
  }
  g.begin()
  const attempts = [0, 0],
    makes = [0, 0],
    boards = [0, 0]
  let last = ''
  for (let t = 0; t < 120 * 900 && !g.final; t++) {
    if (g.stop) g.begin()
    g.step(1 / 120)
    if (g.stage === 'shot' && last !== 'shot') {
      attempts[g.side]++
      if (g.made) makes[g.side]++
    }
    if (last === 'rebound' && g.stage === 'read') boards[g.side]++
    last = g.stage
  }
  assert(g.final)
  return [Number(g.score[0] > g.score[1]), g.score[0] - g.score[1], +both, ...attempts, ...makes, ...boards]
}
if (!isMainThread) {
  const { route, start, count } = workerData
  parentPort.postMessage(Array.from({ length: count }, (_, j) => simulate(start + j, route)))
} else if (process.argv[1]?.endsWith('balance.js')) {
  const n = Number(process.argv[2] || 36)
  const routes = ['baseline', 'clinic', 'workout', 'conditioning', 'draw', 'trial']
  console.log(
    'route, n, wins, mean margin, both schemes available %, FGA home/away, FGM home/away, second chances home/away',
  )
  await Promise.all(
    routes.map(async (route) => {
      const result = await new Promise((resolve, reject) =>
        new Worker(new URL(import.meta.url), { workerData: { route, start: 0, count: n } })
          .on('message', resolve)
          .on('error', reject),
      )
      const mean = result[0].map((_, j) => result.reduce((sum, row) => sum + row[j], 0) / n)
      console.log(
        route,
        n,
        Math.round(mean[0] * n),
        mean[1].toFixed(2),
        Math.round(mean[2] * 100),
        ...mean.slice(3).map((x) => x.toFixed(1)),
      )
    }),
  )
}
