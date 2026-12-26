// A two-foot finish. Distances are in meters from the rim along the approach vector.
const unit = (t) => Math.max(0, Math.min(1, t))
const ease = (t) => unit(t) ** 2 * (3 - 2 * unit(t))
const lerp = (a, b, t) => a + (b - a) * t
export function gather(g) {
  const p = g.holder
  if (!p || g.clock < 0.91 || g.shotClock < 0.91 || p.height < 1.93 || g.gap(p) < 0.84) return
  const rim = g.hoop.x,
    dist = Math.hypot(rim - p.x, p.z)
  if (dist < 1.13 || dist > 2.15) return
  const x = (rim - p.x) / dist,
    z = -p.z / dist
  if (x * g.dir < 0.36) return
  // A defender or a teammate occupying the landing lane forces a normal shot.
  if (g.ten.some((q) => q !== p && Math.hypot(q.x - rim + x * 0.66, q.z + z * 0.66) < 0.83)) return
  return { p, at: g.time, rim, x, z, dist, angle: p.angle, ball: { ...g.ball }, scale: p.height / 2.03 }
}
export function finishStep(g, dt) {
  const d = g.dunk
  const { p, rim, x, z, dist, scale } = d
  const t = g.time - d.at
  d.t = t
  const plant = 0.22,
    peak = 0.665
  const height = 3.34 - 2.19 * scale
  const flight = Math.sqrt((2 * height) / 9.81)
  const airTime = t - plant,
    fall = t - peak
  const up = unit(airTime / (peak - plant))
  const down = unit(fall / flight)
  d.lift = height * (up * (2 - up) - down * down)
  const land = fall - flight
  d.dip = 0.19 * Math.sin(Math.PI * unit(t / plant)) + 0.22 * Math.sin(Math.PI * unit(land / 0.25))
  d.blend = ease(t / 0.12) * (1 - ease(land / 0.24))
  // Carry the last stride through the plant, then swing under the cylinder.
  const toPlant = (dist - 1.04) * (1 - (1 - unit(t / plant)) ** 1.4)
  const gap = dist - toPlant - 0.58 * up + 0.09 * down
  const dx = rim - x * gap,
    dz = -z * gap
  p.vx = (dx - p.x) / dt
  p.vz = (dz - p.z) / dt
  p.x = dx
  p.z = dz
  const turn = Math.atan2(x, z) - d.angle
  p.angle = d.angle + Math.atan2(Math.sin(turn), Math.cos(turn)) * ease(t / 0.24)
  p.step += dt * Math.hypot(p.vx, p.vz) * 2.18
  p.jump = d.lift / scale
  p.raise = p.reach = 0
  if (g.stage === 'load') {
    const pull = ease(t / 0.195),
      raise = ease((t - 0.15) / 0.34)
    // Keep the ball outside the front iron until it clears the cylinder.
    const reach = lerp(0.46, 0.34, raise) + 0.17 * ease((t - 0.51) / 0.12)
    const clearance = lerp(0.47, 0, ease((t - 0.49) / 0.13))
    const lateral = 0.19 * (1 - raise)
    const forward = Math.min(reach, gap - clearance)
    const y =
      lerp(1.17 * scale - d.dip, 2.19 * scale, raise) +
      d.lift +
      0.085 * Math.sin(Math.PI * unit((t - 0.37) / 0.24))
    g.ball.x = lerp(d.ball.x, p.x + x * forward + z * lateral, pull)
    g.ball.z = lerp(d.ball.z, p.z + z * forward - x * lateral, pull)
    g.ball.y = lerp(d.ball.y, y, pull)
    if (t >= 0.625) g.shoot()
  }
  if (land > 0.25) g.dunk = null
}
