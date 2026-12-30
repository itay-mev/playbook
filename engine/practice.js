// Sample the drill clock directly so skipping or pausing never changes a trial result.
const pi = Math.PI
const mix = (a, b, u) => a + (b - a) * u
const unit = (x) => Math.min(1, Math.max(0, x))
const smooth = (x) => {
  const t = unit(x)
  return t * t * (3 - 2 * t)
}
const between = (a, b, t) => a.map((v, i) => mix(v, b[i], t))
const sides = [-1, 1]
const depth = (camera) => Math.max(1, 1.68 / camera.aspect)

function pose(view, rigs, player, i, x, z, angle, motion) {
  const p = { ...player, i, x, z, angle, team: 0, vx: 0, vz: 0, step: 0, reach: 0, raise: 0, jump: motion.jump }
  rigs[p.look](p, { side: 0, kits: [view.kit], time: view.time }, { ...motion, articulate: true })
}

export function conditioning(view, rigs, camera) {
  const { time, conditioning: players } = view
  const front = Math.floor(players.length / 2)
  players.forEach((player, i) => {
    const back = i >= front
    const count = back ? players.length - front : front
    const stagger = players.length % 2 ? 0 : back ? 0.25 : -0.25
    const x = ((back ? i - front : i) - (count - 1) / 2 + stagger) * (back ? 2.58 : 2.06)
    // Stagger the squad slightly, while keeping the same cadence.
    const t = Math.max(0, time - (i * 0.053) % 0.165)
    const run = smooth(t / 0.3) * (1 - smooth((t - 2.86) / 0.38))
    const cycle = 2 * pi * t / 0.58
    const lift = Math.sin(cycle)
    const drill = Math.max(0, t - 3.24)
    const rep = drill < 3.36 ? drill % 1.12 : 0
    const dip = smooth(rep / 0.26) - smooth((rep - 0.26) / 0.16)
    const fly = unit((rep - 0.42) / 0.47)
    const land = smooth((rep - 0.89) / 0.09) - smooth((rep - 0.98) / 0.14)
    const reach = smooth((rep - 0.25) / 0.29) - smooth((rep - 0.72) / 0.33)
    const jump = 1.08 * fly * (1 - fly) + run * 0.043 * lift * lift
    const hip = 0.92 + jump - dip * 0.28 - land * 0.16 - run * 0.067
    const lean = 0.06 + 0.47 * dip + 0.23 * land + Math.sin(t * 4.5 + i) * 0.023
    const feet = sides.map((s) => {
      const up = run * Math.max(0, lift * s)
      return [s * (0.26 - 0.11 * run), 0.103 + jump + 0.33 * up, up * 0.43 - 0.11 * jump]
    })
    const hands = sides.map((s) => {
      const rest = [s * 0.37, hip + 0.09, 0.2 - dip * 0.31]
      const pumping = [s * 0.32, hip + 0.46 - s * lift * 0.27, 0.32 - s * lift * 0.2]
      const hand = between(between(rest, pumping, run), [s * 0.43, hip + 1.29, 0.17], reach)
      hand[2] += 0.57 * Math.sin(pi * reach)
      return hand
    })
    pose(view, rigs, player, i, x, back ? -1.36 : 1.08, 0, {
      hip, jump, feet, hands,
      body: [lean, 0.14 * run * lift, 0],
      head: [-0.8 * lean - 0.18 * reach, 0, 0],
    })
  })
  const move = smooth(time / 7)
  const distance = (8.62 + Math.max(0, players.length - 7) * 0.88 - move * 0.43) * depth(camera)
  camera.position.set(mix(-1.12, 0.82, move), mix(4.05, 2.87, move), distance)
  camera.lookAt(0, 1.07, 0)
}

// The passer and shooter share the same catch and release points in local rig units.
function world(p, offset) {
  const scale = p.height / 2.03
  const [side, up, front] = offset
  const sin = Math.sin(p.angle), cos = Math.cos(p.angle)
  return [p.x + scale * (front * sin + side * cos), up * scale, p.z + scale * (front * cos - side * sin)]
}
function palms([side, up, front]) {
  return sides.map((s) => [side + s * 0.137, up - 0.04, front - 0.052])
}
function flight(a, b, u, loft) {
  const result = between(a, b, u)
  result[1] += 4 * loft * u * (1 - u)
  return result
}

export function shootingTrial(view, rigs, camera) {
  const { time, player: shooter, shots } = view
  const rebounder = view.rebounder ?? { look: shooter.look === 0 ? 1 : 0, n: 0, height: 2.03 }
  const index = Math.min(4, Math.floor(time / 2.1))
  const t = time - 2.1 * index
  const hit = shots[index]
  const final = index === 4
  const launch = 0.5, rim = 1.37, caught = 1.73, feed = 1.96
  const start = { ...shooter, x: 7.2, z: 0, angle: pi / 2 }
  const dip = smooth((t - 0.16) / 0.11) - smooth((t - 0.27) / 0.06)
  const air = unit((t - 0.33) / 0.47)
  const jump = 1.08 * air * (1 - air)
  const land = smooth((t - 0.8) / 0.095) - smooth((t - 0.895) / 0.18)
  const hip = 0.925 + jump - 0.18 * dip - 0.13 * land
  const raise = smooth((t - 0.29) / (launch - 0.29))
  const follow = smooth((t - launch) / 0.115)
  const down = smooth((t - 0.87) / 0.51)
  const ready = final ? 0 : smooth((t - 1.77) / 0.33)
  const hold = [0, 1.29, 0.62]
  const gather = between([0, 1.29 - dip * 0.24, 0.62 - dip * 0.125], [0, 2.245, 0.403], raise)
  gather[1] += jump
  const hands = palms(gather).map((hand, j) => {
    const finish = [sides[j] * (j ? 0.42 : 0.18), hip + (j ? 0.9 : 1.14), j ? 0.42 : 0.48]
    const relaxed = [sides[j] * 0.39, 1.06, 0.24]
    return between(between(hand, finish, follow), between(relaxed, palms(hold)[j], ready), down)
  })
  pose(view, rigs, shooter, 0, start.x, start.z, start.angle, {
    hip, jump, hands,
    feet: sides.map((s) => [0.19 * s, 0.103 + jump, 0.08 * s - jump * 0.24]),
    body: [0.06 + 0.27 * dip - 0.13 * raise * (1 - down) + 0.18 * land, 0, 0],
    head: [-0.22 - 0.27 * dip - 0.09 * land, 0, 0],
  })

  // Follow a clean make down through the net or meet a miss outside the front lip.
  const catchAngle = hit ? 0.46 : -0.59
  const turn = smooth((t - 1.04) / 0.51) - smooth((t - caught) / (feed - caught))
  const passer = { ...rebounder, x: 12.34, z: -0.56, angle: mix(-1.23, catchAngle, turn) }
  const catchJump = hit ? 0 : 0.34
  const hop = catchJump * Math.sin(pi * unit((t - 1.48) / 0.5))
  const collect = smooth((t - 1.23) / 0.46)
  const throwBall = smooth((t - 1.83) / (feed - 1.83))
  const receive = [0, hit ? 1.65 : 1.95 + catchJump, 0.61]
  const outlet = [0, 1.46, 0.74]
  const chest = [0, 1.35 + hop, 0.42]
  const cradled = between(between(receive, chest, smooth((t - caught) / 0.145)), outlet, final ? 0 : throwBall)
  const catchHands = palms(cradled).map((hand, j) => {
    const open = [sides[j] * 0.4, 1.07 + 0.04 * Math.sin(t * 6), 0.29]
    const relax = between(palms(outlet)[j], open, smooth(t / 0.42))
    return between(relax, hand, collect)
  })
  pose(view, rigs, rebounder, 1, passer.x, passer.z, passer.angle, {
    jump: hop, hip: 0.92 + hop, hands: catchHands,
    head: [-0.54 * turn, 0, 0],
    body: [0.09, 0, 0],
  })
  const toShooter = world(start, hold)
  const fromPasser = world({ ...passer, angle: -1.23 }, outlet)
  const target = hit ? [12.68, 3.05, 0] : [12.28, 3.18, 0]
  let ball
  if ((index > 0 && t < 0.16) || (!final && t >= feed)) {
    const elapsed = (t < 0.16 ? t + 2.1 : t) - feed
    ball = flight(fromPasser, toShooter, elapsed / 0.3, 0.11)
  } else if (t < launch) {
    ball = world(start, gather)
  } else if (t < rim) {
    const h = unit((launch - 0.33) / 0.47)
    const origin = world(start, [0, 2.245 + 1.08 * h * (1 - h), 0.403])
    ball = flight(origin, target, (t - launch) / (rim - launch), 1.25)
  } else if (t < caught) {
    const end = world({ ...passer, angle: catchAngle }, receive)
    ball = flight(target, end, (t - rim) / (caught - rim), hit ? 0.03 : 0.245)
  } else ball = world(passer, cradled)

  const move = smooth(time / 10.5)
  const track = smooth((t - launch) / 0.86) - smooth((t - 1.57) / 0.53)
  camera.position.set(11.85 - move * 4.25, 1.64 + 1.48 * move, 8.7 * depth(camera))
  camera.lookAt(9.86 + 0.43 * track, 1.83 + 0.24 * track, 0)
  const elapsed = Math.max(0, t - rim)
  const swish = hit ? Math.sin(elapsed * 19) * Math.exp(-elapsed * 5) : 0
  const spin = index * 4 * pi + 4 * pi * unit((t - launch) / (caught - launch))
  return { ball: { x: ball[0], y: ball[1], z: ball[2] }, spin, swish }
}
