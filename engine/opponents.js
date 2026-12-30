// Only completed, visible basketball actions inform the next huddle.
export function scout(g, event) {
  g.rivalReads.push({ trip: g.trip, ...event })
}

function response(g) {
  const reads = g.rivalReads
  const shots = reads.filter((r) => r.shooter)
  const makes = shots.filter((r) => r.made)
  const plan = g.rivalPlan
  if (plan?.kind !== 'perimeter' && shots.length >= 2 && shots.slice(-2).every((r) => r.made && r.openThree))
    return { kind: 'perimeter', title: 'Pressure Man', reason: 'Two straight open threes', cover: 'pressure_man' }

  if (plan?.kind !== 'trap' && reads.filter((r) => r.pressSteal).length >= 2)
    return { kind: 'trap', title: 'Backcourt trap', reason: 'Two steals in the press', cover: 'pressure_man_press' }

  // Stats travel with the player during a substitution. Court slots do not.
  for (const p of g.home) {
    if (p.stats === plan?.target) continue
    const baskets = makes.filter((r) => r.shooter === p.stats).length
    if (baskets >= 3 && baskets > makes.length / 2)
      return {
        kind: 'double',
        title: 'Double #' + p.n,
        reason: baskets + ' of your last ' + makes.length + ' baskets',
        target: p.stats,
        cover: 'pressure_man',
      }
  }

  if (g.rivalCover !== 'zone_2_3' && makes.filter((r) => r.inside).length >= 3)
    return { kind: 'paint', title: '2-3 Zone', reason: 'Three baskets inside', cover: 'zone_2_3' }

  const boards = reads.filter((r) => r.rebound !== undefined)
  const won = boards.filter((r) => r.rebound === 0).length
  if (plan?.kind !== 'crash' && won >= 4 && won * 3 >= boards.length * 2)
    return { kind: 'crash', title: 'Crash the glass', reason: 'You won ' + won + ' of ' + boards.length + ' boards' }
  return null
}

export function adjustOpponent(g) {
  // A dozen trips is about six chances on each end. Require fresh evidence after a change.
  g.rivalReads = g.rivalReads.filter((r) => g.trip - r.trip < 12)
  g.rivalAdjustment = response(g)
  if (!g.rivalAdjustment) return
  g.rivalPlan = g.rivalAdjustment
  g.rivalCover = g.rivalPlan.cover ?? g.rivalCover
  g.rivalReads = []
}

export function rivalHelper(g) {
  if (g.side || !g.holder || !g.rivalPlan) return -1
  const double = g.rivalPlan.target === g.holder.stats
  const trap = g.rivalPlan.kind === 'trap' && g.dir * g.holder.x < 0
  if (!double && !trap) return -1
  return (g.mark.indexOf(g.holder) + 1) % 5
}
