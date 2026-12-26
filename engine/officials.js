import { freeThrow } from './ratings.js'
// All distances in meters. A foot on the stripe is inside.
export const court = { rim: 12.65, radius: 7.24, corner: 6.71, stripe: 0.064 }
export function threePoint(distance, z) {
  const margin = court.stripe / 2
  return distance > court.radius + margin || Math.abs(z) > court.corner + margin
}
const cap = (x) => Math.max(0, Math.min(1, x))
const mix = (a, b, t) => a + (b - a) * t
const dist = (p, q) => Math.hypot(p.x - q.x, p.z - q.z)
const spot = (x, z, y = 1.15) => ({ x, z, y })
const point = (a, b, t, arc = 0) => ({
  x: mix(a.x, b.x, t),
  z: mix(a.z, b.z, t),
  y: mix(a.y, b.y, t) + arc * 4 * t * (1 - t),
})
const smooth = (t) => cap(t) ** 2 * (3 - 2 * cap(t))
const radius = 0.158
const palmOf = (p, reach = 0.43, height = 1.32) =>
  spot(p.x + Math.sin(p.angle) * reach, p.z + Math.cos(p.angle) * reach, height)

// A dead ball belongs to nobody until the inbounder or official reaches it.
export function looseBall(dir, miss, side = 1) {
  return { vx: dir * (miss ? -1.08 : 0.35), vz: side * (miss ? 0.78 : 1.08), vy: miss ? 1.45 : -4.35 }
}
export function pickupSpot(ball, motion, dir) {
  const lead = motion.bounced ? 0.09 : 0.36
  return spot(ball.x + motion.vx * lead + dir * 0.39, ball.z + motion.vz * lead + Math.sign(motion.vz) * 0.27)
}
export function collect(g, motion, actor, dt) {
  const b = g.ball
  if (!motion.caught) {
    b.x += motion.vx * dt
    b.z += motion.vz * dt
    b.y += (motion.vy - 4.905 * dt) * dt
    motion.vy -= 9.81 * dt
    if (b.y <= radius) {
      b.y = radius
      if (motion.vy < -1) g.sound?.('bounce')
      motion.bounced = true
      motion.vy = motion.vy < -0.65 ? -motion.vy * 0.69 : 0
      motion.vx *= 0.68
      motion.vz *= 0.68
    }
    if (!motion.bounced || dist(actor, b) > 0.75 || b.y < 0.81 && motion.vy > 1.6) return false
    motion.caught = { ...b }
    motion.age = 0
  }
  motion.age += dt
  const u = smooth(motion.age / 0.19)
  g.ball = point(motion.caught, palmOf(actor), u)
  return u === 1
}

// Track the crew at the physics rate so a catch uses the same position as the visible hands.
export function moveCrew(g, dt) {
  const d = g.dir, b = g.ball, f = g.interruption
  const half = Math.max(-11, Math.min(10, d * b.x))
  const toss = g.stage === 'tip' || g.stage === 'setup'
  for (const [i, ref] of g.crew.entries()) {
    const lead = i === (d > 0 ? 1 : 2)
    let x = d * (i === 0 ? Math.max(-10, Math.min(8.55, half - 1))
      : lead ? Math.max(4.8, Math.min(14.72, half + 9)) : Math.max(-13, Math.min(4, half - 5)))
    let z = i === 0 ? -7.86 : lead ? 3.1 : 7.91
    let face = b
    if (toss) {
      x = [0, 5, -3.9][i]
      z = [-1.07, 7.78, -7.96][i]
    } else if (f?.ref === ref) {
      const seek = f.loose && !f.loose.caught
      const stationed = g.stage === 'stripe' || g.stage === 'free'
      const target = seek ? pickupSpot(b, f.loose, d) : stationed ? spot(d * 14.54, 1.73) : spot(d * 12.94, 1.55)
      x = target.x
      z = target.z
      if (!seek && !stationed) face = f.player
    }
    const h = smooth(g.huddle)
    const dx = mix(x, (i - 1) * 1.3, h) - ref.x, dz = mix(z, 0, h) - ref.z
    const speed = f?.ref === ref ? 4.5 : 6.6
    const step = Math.min(1, (speed * dt) / Math.max(0.001, Math.hypot(dx, dz)))
    ref.x += dx * step
    ref.z += dz * step
    const turn = Math.atan2(face.x - ref.x, face.z - ref.z) - ref.angle
    ref.angle += Math.atan2(Math.sin(turn), Math.cos(turn)) * cap(13 * dt)
  }
}
export function resetTeamFouls(g) {
  g.fouls = [0, 0]
  g.lateFoul = [false, false]
}
// The beneficiary is in the bonus before the next common defensive foul.
export function inBonus(g, team) {
  const defense = 1 - team
  return g.fouls[defense] >= (g.overtime ? 3 : 4) || g.lateFoul[defense]
}
function teamFoul(g, team) {
  g.fouls[team]++
  // Scale the NBA's last two minutes to 90-second quarters and 45-second overtimes.
  if (g.clock <= (g.overtime ? 18 : 15)) g.lateFoul[team] = true
}
export function circle(g) {
  const start = [
    [-4.6, 0.4],
    [-1.1, -2.95],
    [-1.12, 3.15],
    [2.8, -2],
    [-0.51, 0],
  ]
  for (const p of g.ten) {
    const [x, z] = start[p.i % 5],
      s = p.team ? -1 : 1
    Object.assign(p, { x: x * s, z, angle: Math.atan2(-x * s, -z) })
  }
  g.ball = spot(0, -0.72, 1.32)
  g.crew = [[0, -1.07], [5, 7.78], [-3.9, -7.96]].map(([x, z]) => ({ x, z, angle: Math.atan2(-x, -z) }))
  g.holder = null
  resetTeamFouls(g)
  g.foulSignal = 0
  g.huddle = 0
}
export function tip(g) {
  const chance =
    0.5 + (g.home[4].height - g.away[4].height) * 0.6 + (g.home[4].skill - g.away[4].skill) * 0.006
  g.tipWinner = (g.rng() + g.rng() + g.rng()) % 1 < chance ? 0 : 1
  g.set('tip')
  g.sound?.('whistle')
}
function jump(g) {
  const t = g.age,
    s = g.tipWinner ? -1 : 1
  for (const p of [g.home[4], g.away[4]]) {
    const win = p.team === g.tipWinner
    p.jump = Math.sin(Math.PI * cap((t - (win ? 0.68 : 0.63)) / 0.76)) * (win ? 0.76 : 0.62)
    p.raise = cap((t - 0.62) * 5) * cap((1.46 - t) * 5)
  }
  const guard = g.tipWinner ? g.away[1] : g.home[1]
  if (t < 0.28) g.ball = point(spot(0, -0.72, 1.32), spot(0, -0.53, 1.98), t / 0.28)
  else if (t < 1.08) g.ball = point(spot(0, -0.53, 1.98), spot(0, 0, 3.18), (t - 0.28) / 0.8, 0.94)
  else {
    const u = cap((t - 1.08) / 0.43)
    guard.reach = Math.sin(u * Math.PI)
    g.ball = point(spot(0, 0, 3.18), spot(guard.x - s * 0.26, guard.z + 0.25, 1.35), u, 0.39)
    if (u === 1) {
      g.holder = guard
      g.possession(g.tipWinner, guard)
      g.notify(guard.name + ' wins possession')
    }
  }
}
function whistle(g, p, type) {
  p.fouls++
  g.foulSignal = 1.9
  g.sound?.('whistle')
  g.notify(type + '  ·  #' + p.n + ' ' + p.name + '  ·  ' + p.fouls + ' PF')
  if (p.fouls >= 6) g.disqualified = p
}
function replace(g) {
  if (!g.disqualified) return
  const p = g.disqualified
  const replacement = g.reserves[p.team].filter((r) => r.fouls < 6).sort((a, b) => b.skill - a.skill)[0]
  if (replacement) {
    g.notify(p.name + ' fouls out  ·  ' + replacement.name + ' checks in')
    g.swap(p, replacement)
  }
  g.disqualified = null
}
function contact(g, attacker) {
  return g.defending.reduce((a, b) => (dist(a, attacker) < dist(b, attacker) ? a : b))
}
export function shootingContact(g, arc) {
  const p = contact(g, g.shooter)
  if (dist(p, g.shooter) > 1.68 || g.rng() > (arc ? 0.035 : 0.115)) return
  whistle(g, p, 'Shooting foul')
  teamFoul(g, p.team)
  g.pendingShots = g.made ? 1 : arc ? 3 : 2
}
export function reachIn(g) {
  const p = contact(g, g.holder)
  if (dist(g.holder, p) > 1.6 || g.rng() > (g.cover.includes('press') ? 0.07 : 0.023)) return false
  const charge = g.stage === 'drive' && g.rng() < 0.32
  if (charge) {
    whistle(g, g.holder, 'Charge')
    replace(g)
    startBreak(g, 1 - g.side, p, 0, true)
  } else {
    whistle(g, p, 'Reach-in')
    const penalty = inBonus(g, g.side)
    teamFoul(g, p.team)
    startBreak(g, g.side, g.holder, penalty ? 2 : 0, false)
  }
  return true
}
export function afterShot(g) {
  if (!g.pendingShots) return false
  startBreak(g, g.side, g.shooter, g.pendingShots, false, true)
  g.pendingShots = 0
  return true
}
function startBreak(g, side, player, count, change, fromRim = false) {
  replace(g)
  const dir = (side ? -1 : 1) * (g.q >= 3 ? -1 : 1)
  const team = side ? g.away : g.home,
    opponents = side ? g.home : g.away
  const spots = new Map(),
    others = team.filter((p) => p !== player)
  if (count) {
    g.shooter = player
    spots.set(player, spot(dir * 8.18, 0))
    others.forEach((p, i) =>
      spots.set(p, spot(dir * (i < 2 ? 10.78 : 4.2), (i % 2 ? 1 : -1) * (i < 2 ? 2.82 : 3.3))),
    )
    opponents.forEach((p, i) =>
      spots.set(p, spot(dir * [4.8, 9.6, 9.6, 11.9, 11.9][i], [0, 2.83, -2.83, 2.83, -2.83][i])),
    )
  } else {
    const x = Math.max(-11, Math.min(11, player.x)),
      z = player.z < 0 ? -7.98 : 7.98
    spots.set(player, spot(x, z))
    spots.set(others[0], spot(x - dir * 1.6, z * 0.57))
    opponents.forEach((p, i) =>
      spots.set(p, spot(Math.max(-13, Math.min(13, x + dir * (i + 1))), z * (0.61 - i * 0.21))),
    )
  }
  g.interruption = {
    side,
    dir,
    player,
    count,
    change,
    attempt: 1,
    ref: count ? g.crew[dir > 0 ? 1 : 2] : null,
    loose: fromRim ? looseBall(dir, !g.made) : null,
    spots,
    from: { ...g.ball },
    receiver: others[0],
  }
  g.holder = null
  g.flight = null
  g.set('lineup')
}
export function baseline(g, thrower, mode) {
  const dir = g.dir
  const quarter = mode !== 'baseline'
  const receiver = thrower === g.pg ? g.attacking[1] : g.pg
  const spots = new Map()
  const lane = thrower.z < 0 ? -1 : 1
  spots.set(thrower, quarter ? spot(-dir * 0.75, 7.98) : spot(-dir * 14.53, lane * 1.53))
  spots.set(receiver, quarter ? spot(-dir * 2.3, 4.3) : spot(-dir * 9.5, lane * 1.79))
  for (const p of g.ten) {
    if (spots.has(p)) continue
    const slot = p.i % 5
    const x = quarter ? (p.team === g.side ? 1.2 : 4.25) : -6.4 + (p.team === g.side ? 0 : 3.8)
    spots.set(p, spot(dir * (x + [0, 1, 1, 2.5, 2.5][slot]), [-1, -5.9, 5.9, 3, -3][slot]))
  }
  g.interruption = {
    quick: true,
    carry: !quarter,
    side: g.side,
    dir,
    player: thrower,
    count: 0,
    spots,
    from: { ...g.ball },
    receiver,
  }
  g.holder = null
  g.set('lineup')
}
function deliver(g, f, palm, t) {
  // A two-handed push down to the hardwood, then a slower rise to the shooter.
  const windup = smooth(t / 0.17)
  f.refHands = 1 - smooth((t - 0.19) / 0.24)
  if (!f.release) {
    g.ball = palmOf(f.ref, 0.43 + windup * 0.25, 1.32 - windup * 0.3)
    if (windup === 1) {
      f.release = { ...g.ball }
      f.floor = { ...point(f.release, palm, 0.56), y: radius }
      g.sound?.('pass')
    }
    return
  }
  const u = cap((t - 0.17) / 0.76)
  if (u < 0.53) g.ball = point(f.release, f.floor, u / 0.53, 0.2)
  else {
    if (!f.bounced) g.sound?.('bounce')
    f.bounced = true
    g.ball = point(f.floor, palm, (u - 0.53) / 0.47, 0.16)
  }
  f.playerHands = smooth((u - 0.53) / 0.38)
  if (u === 1) {
    f.release = f.floor = null
    f.bounced = false
    g.set('stripe')
  }
}
function foulStep(g, dt) {
  const f = g.interruption,
    { player, dir, count, side } = f,
    t = g.age
  for (const p of g.ten) {
    if (p === g.dunk?.p) continue
    const q = f.spots.get(p) || p,
      dx = q.x - p.x,
      dz = q.z - p.z
    const speed = Math.min(5.8, dist(q, p) / dt)
    const a = Math.atan2(dx, dz)
    p.vx = Math.sin(a) * speed
    p.vz = Math.cos(a) * speed
    p.x += p.vx * dt
    p.z += p.vz * dt
    p.step += speed * dt * 2.18
    const angle =
      speed > 0.15
        ? a
        : p === player
          ? count
            ? (dir * Math.PI) / 2
            : Math.atan2(f.receiver.x - p.x, f.receiver.z - p.z)
          : Math.atan2(player.x - p.x, player.z - p.z)
    p.angle += Math.atan2(Math.sin(angle - p.angle), Math.cos(angle - p.angle)) * Math.min(1, 14 * dt)
    p.jump = Math.max(0, p.jump - dt * 2.5)
    p.raise = Math.max(0, p.raise - dt * 5)
    p.reach = Math.max(0, p.reach - dt * 5)
  }
  const palm = palmOf(player)
  if (g.stage === 'lineup') {
    if (count) {
      if (f.collected) g.ball = palmOf(f.ref)
      else if (f.loose) {
        const ready = collect(g, f.loose, f.ref, dt)
        f.refHands = f.loose.caught ? 1 : smooth((0.94 - dist(f.ref, g.ball)) / 0.4) * smooth((1.95 - g.ball.y) / 0.65)
        if (!ready) return
        f.loose = null
      } else {
        // A reach-in in the bonus starts in the ball handler's hands.
        f.feedTime ??= Math.max(0.45, dist(f.from, f.ref) / 10)
        const u = cap(t / f.feedTime)
        g.ball = point(f.from, palmOf(f.ref), u, 0.4)
        f.refHands = smooth((u - 0.65) / 0.32)
        if (u < 1) return
      }
      f.collected = true
      if (dist(f.ref, spot(dir * 12.94, 1.55)) > 0.05) return
    } else if (f.carry) {
      g.ball = palm
      f.playerHands = 1
    } else {
      const u = cap(t / Math.max(0.58, dist(f.from, f.spots.get(player)) / 12))
      g.ball = point(f.from, palm, u, 0.36)
      f.playerHands = smooth((u - 0.76) / 0.23)
      if (u < 1) return
    }
    if (
      t > (f.quick ? 0.36 : 1.25) &&
      [...f.spots].every(([p, q]) => (f.quick && p !== player && p !== f.receiver) || dist(p, q) < 0.025)
    ) {
      // Substitutes report before a throw-in or the last live free throw.
      if (!f.quick && (!count || f.attempt === count)) {
        if (!f.checkedIn) {
          f.checkedIn = true
          g.checkIn(count ? player : null)
          if (g.subWait) return
        }
      }
      if (count) {
        g.notify('Free throws  ·  ' + player.name + '  ·  ' + f.attempt + ' / ' + count)
        g.set('deliver')
      } else {
        if (!f.quick) g.notify('Sideline inbound')
        g.ball = palm
        g.set('inbound')
      }
    }
  } else if (g.stage === 'deliver') {
    deliver(g, f, palm, t)
  } else if (g.stage === 'inbound') {
    const delay = f.quick ? 0.2 : 0.35
    const u = cap((t - delay) / 0.43)
    player.reach = smooth((t - delay + 0.13) / 0.13) * (1 - smooth(u * 1.5))
    f.playerHands = 1 - smooth(u * 7)
    f.receiver.reach = smooth((u - 0.52) / 0.42)
    if (!f.release) {
      g.ball = palmOf(player, 0.43 + player.reach * 0.26)
      if (t >= delay) {
        f.release = { ...g.ball }
        g.sound?.('pass')
      }
      return
    }
    g.ball = point(f.release, palmOf(f.receiver, 0.54), u, 0.26)
    if (u === 1) {
      g.interruption = null
      g.holder = f.receiver
      if (f.quick) g.set(f.receiver.x * g.dir < 3 ? 'advance' : 'read')
      else if (f.change) g.deadBall(side, f.receiver)
      else {
        g.shotClock = Math.max(14, g.shotClock)
        g.set('read')
      }
    }
  } else if (g.stage === 'stripe') {
    const up = cap((t - 0.41) / 0.3)
    const dribble = Math.abs(1 - 2 * cap(t / 0.41))
    if (t >= 0.205 && !f.bounced) {
      f.bounced = true
      g.sound?.('bounce')
    }
    f.playerHands = smooth((dribble - 0.72) / 0.28)
    player.raise = up
    g.ball = {
      ...palm,
      y: mix(mix(radius, 1.32, dribble * (1.3 - 0.3 * dribble)), player.height + 0.27, up),
    }
    if (t >= 0.71) {
      f.from = { ...g.ball }
      f.made = g.rng() < freeThrow(player) + (side ? 0 : g.freeThrowBonus)
      g.set('free')
    }
  } else if (g.stage === 'free') {
    const u = cap(t / 0.86)
    f.playerHands = 0
    player.raise = cap(1.6 - u * 2)
    g.ball = point(f.from, spot(dir * (court.rim - (f.made ? 0 : 0.225)), 0, 3.05), u, 1.28)
    if (u < 1) return
    player.stats.fta++
    g.revision++
    if (f.made) {
      player.stats.ft++
      g.points(side, 1)
      player.pts++
      g.scoringSide = side
      g.flash = 0.7
      g.sound?.('net')
    } else g.sound?.('rim')
    if (f.attempt < count) {
      f.attempt++
      f.loose = looseBall(dir, !f.made)
      f.bounced = false
      f.collected = false
      g.set('lineup')
    } else {
      g.interruption = null
      if (f.made) g.fly('net', { ...g.ball, y: 2.34 }, 0.16, 0)
      else g.fly('rebound', spot(dir * 10.7, (g.rng() - 0.5) * 3, 2.42), 0.63, 0.53)
    }
  }
}
export function officiate(g, dt) {
  g.foulSignal = Math.max(0, g.foulSignal - dt)
  if (g.stage === 'tip') jump(g)
  else if (g.interruption) foulStep(g, dt)
  else return false
  return true
}
