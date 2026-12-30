import { Worker, isMainThread, workerData, parentPort } from 'node:worker_threads'
import { Campaign, candidate, schedule } from './campaign.js'
import { Game, catalog } from './game.js'
import { choices } from './journey.js'
import assert from 'node:assert/strict'

if (isMainThread) {
  const n = Number(process.argv[2] || 60)
  for (const path of process.argv[3] === 'tour' ? ['tour'] : ['top', 'bottom', 'mixed']) {
    const results = await Promise.all(
      Array.from(
        { length: 4 },
        (_, i) =>
          new Promise((res, rej) =>
            new Worker(new URL(import.meta.url), { workerData: { path, i, n } })
              .on('message', res)
              .on('error', rej),
          ),
      ),
    )
    const games = results.flat()
    console.log(
      path,
      games.length,
      games.reduce((a, b) => a + b.played, 0),
      'matches, reached act 2, act 3, won',
      ...[1, 2].map((x) => games.filter((n) => n.act >= x).length),
      games.filter((n) => n.champion).length,
    )
  }
} else {
  const { path, i, n } = workerData
  globalThis.document = { querySelector: () => ({}) }
  globalThis.localStorage = { setItem() {} }
  let g
  const c = new Campaign({
    fresh: (...args) => (g = new Game(...args)),
    face: () => '',
    act: () => '',
    format: () => '',
    list: () => '',
    panel: () => {},
  })
  const go = (key) => c.command(key)
  c.profile.coaches = Object.keys(catalog.coaches)
  const results = []
  for (let j = i; j < n; j += 4) {
    c.start(0)
    const r = c.current
    r.seed = 129 + j * 7951
    schedule(r)
    r.tour = path === 'tour'
    go('coach-' + Object.keys(catalog.coaches)[j % 5])
    for (let k = 0; k < 7; k++)
      go('draft-' + Number(candidate(r.seed, k * 2 + 1).skill > candidate(r.seed, k * 2).skill))
    const pin =
      r.coach === 'terance_caelan'
        ? 'zone_3_2'
        : r.coach === 'harley_ramsey'
          ? 'pressure_man_press'
          : 'pick_and_roll'
    while (!r.outcome) {
      assert(r.results.length < 150, 'No progression after 150 fixtures')
      if (!r.rematches) {
        const pair = choices(r)
        const id =
          path === 'mixed' || path === 'tour'
            ? ['conditioning', 'workout', 'draw', 'clinic', 'trial', 'spotlight', 'stripe', 'bench', 'remove', 'workshop'].find((k) => pair.includes(k))
            : pair[Number(path === 'bottom')]
        go('stop-' + id)
        if (id === 'workshop') {
          const from = ['isolation', 'space_and_pace', 'pick_and_roll'].find((k) => r.deck.includes(k))
          go('edit-' + r.deck.indexOf(from))
          go('install-' + (from === 'pick_and_roll' ? 'isolation' : 'pick_and_roll'))
        } else if (c.page === 'decision') go('take-0')
        if (c.page === 'removal') go('leavecard')
        if (c.page === 'film' || c.page === 'notice') go('continue')
      }
      go('play')
      assert(!g.final)
      for (const kind of ['offense', 'defense']) {
        let pos
        const find = () =>
          g.hand.includes(pin) && catalog.cards[pin].kind === kind
            ? g.hand.indexOf(pin)
            : g.hand.findIndex((k) => catalog.cards[k].kind === kind)
        while ((pos = find()) < 0 && g.swaps) if (!g.exchange(g.hand.length - 1)) break
        if (pos >= 0) g.play(pos)
      }
      g.begin()
      for (let t = 0; !g.final && t < 120 * 900; t++) {
        if (g.stop) g.begin()
        g.step(1 / 120)
      }
      assert(g.final)
      c.finish(g)
      if (r.reward) {
        go('spoils')
        go('skip')
      }
      if (r.event === 'camp') go('drill')
      while (r.event) go('pass')
    }
    results.push({ act: r.act, played: r.results.length, champion: r.outcome === 'Champions' })
  }
  parentPort.postMessage(results)
}
