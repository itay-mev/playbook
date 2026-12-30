// Photograph the match rigs with the usual uniforms, floor, basket and ball.
import * as T from 'three'
import { arena, basketball, hoop, player } from './arena.js'
import { coachFigure } from './coaches.js'
import { identity } from './teams.js'
const world = new T.Scene()
const camera = new T.PerspectiveCamera(40, 1.5, 0.04, 85)
const renderer = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true })
renderer.setSize(1080, 720)
renderer.shadowMap.enabled = true
renderer.shadowMap.type = T.PCFSoftShadowMap

// Rows of stadium lights in the background of the low baseline cameras.
function rafters() {
  const c = canvas(1200, 800)
  const bg = c.createLinearGradient(0, 0, 0, 800)
  bg.addColorStop(0, '#090c18')
  bg.addColorStop(0.65, '#292939')
  bg.addColorStop(1, '#563738')
  c.fillStyle = bg
  c.fillRect(0, 0, 1200, 800)
  for (const side of [-1, 1]) {
    c.save()
    c.translate(600 + side * 486, 150 + (side < 0 ? 48 : 0))
    c.rotate(-side * 0.31)
    for (const y of [0, 245]) {
      c.fillStyle = '#12131b'
      c.fillRect(side < 0 ? -680 : -427, y - 24, 1107, 48)
      c.fillStyle = '#313241'
      c.fillRect(side < 0 ? -680 : -427, y + 24, 1107, 5)

      for (let i = -8; i <= 8; i++) {
        if (Math.abs(i) === 4 || Math.abs(i) > 6) continue
        const x = i * 53
        const glow = c.createRadialGradient(x, y, 3, x, y, 118)
        glow.addColorStop(0, '#fffdf5ff')
        glow.addColorStop(0.17, '#fff5df90')
        glow.addColorStop(0.48, '#ffcd9030')
        glow.addColorStop(1, '#ffdf9600')
        c.fillStyle = glow
        c.fillRect(x - 119, y - 119, 238, 238)
        c.fillStyle = '#fffce9'
        c.beginPath()
        c.arc(x, y, 11, 0, 7)
        c.fill()
      }
    }
    c.restore()
  }
  const map = new T.CanvasTexture(c.canvas)
  map.colorSpace = T.SRGBColorSpace
  return map
}
world.background = rafters()

world.fog = new T.FogExp2('#1b1b2c', 0.028)
const key = new T.DirectionalLight('#ffe5be', 2.45)
key.position.set(7, 12, 5)
key.castShadow = true
Object.assign(key.shadow.camera, { left: -16, right: 16, top: 14, bottom: -14, near: 0.1, far: 40 })
key.shadow.mapSize.set(2048, 2048)
key.shadow.normalBias = 0.016
const rim = new T.DirectionalLight('#ffdea3', 3.25)
rim.position.set(-5, 4, -7)
const front = new T.DirectionalLight('#eef4ff', 1.04)
front.position.set(1, 2, 7)
world.add(key, rim, front, new T.HemisphereLight('#fff7ef', '#dc947c', 1.3))
arena(world)
hoop(world, 1)
hoop(world, -1)
const ball = basketball(world)
ball.scale.setScalar(1.19)
ball.rotation.set(0.38, 1.3, -0.48)
const group = new T.Group()
world.add(group)
const coach = coachFigure('kyro_austin')
group.add(coach.model)
const rigs = Array.from({ length: 10 }, (_, i) => player(world, i, i >= 5, []))
const kits = [identity(0, 0), identity(1, 6)]
const nums = [3, 11, 21, 32, 44, 7, 23, 12, 15, 55]
const half = Math.PI / 2
function actor(i, x, z, angle, pose = {}) {
  const p = {
    i,
    x,
    z,
    angle,
    team: +(i >= 5),
    n: nums[i],
    height: [1.88, 1.93, 2, 2.07, 2.17][i % 5],
    step: 0,
    vx: 0,
    vz: 0,
    jump: 0,
    reach: 0,
    raise: 0,
    ...pose,
  }
  rigs[i](p, { kits, time: 0, side: 0 }, pose)
}
function lens(from, aim, fov, roll = 0) {
  camera.position.set(...from)
  camera.lookAt(...aim)
  camera.rotateZ(roll)
  camera.fov = fov
  camera.updateProjectionMatrix()
}
function rock(x, y, z) {
  ball.visible = true
  ball.position.set(x, y, z)
}
function canvas(w, h) {
  const c = document.createElement('canvas')
  c.width = w
  c.height = h
  return c.getContext('2d')
}
function paintBoard() {
  const c = canvas(512, 308)
  c.fillStyle = '#26242a'
  c.fillRect(0, 0, 512, 308)
  c.fillStyle = '#fff9e5'
  c.fillRect(9, 9, 494, 290)
  c.strokeStyle = '#727b89'
  c.lineWidth = 5
  c.strokeRect(26, 28, 460, 253)
  c.strokeRect(197, 28, 118, 98)
  c.beginPath()
  c.arc(256, 126, 39, 0, Math.PI * 2)
  c.stroke()
  c.beginPath()
  c.arc(256, 49, 175, 0, Math.PI)
  c.stroke()
  for (const [x, y] of [
    [86, 80],
    [151, 198],
    [339, 148],
    [430, 91],
    [248, 251],
  ]) {
    c.strokeStyle = '#1268a0'
    c.lineWidth = 10
    c.beginPath()
    c.arc(x, y, 13, 0, Math.PI * 2)
    c.stroke()
    c.strokeStyle = '#d03826'
    c.beginPath()
    c.moveTo(x + 19, y - 37)
    c.lineTo(x + 41, y - 15)
    c.moveTo(x + 19, y - 15)
    c.lineTo(x + 41, y - 37)
    c.stroke()
  }
  c.beginPath()
  c.moveTo(157, 178)
  c.quadraticCurveTo(163, 109, 248, 81)
  c.lineTo(225, 70)
  c.moveTo(248, 81)
  c.lineTo(235, 106)
  c.stroke()
  const map = new T.CanvasTexture(c.canvas)
  map.colorSpace = T.SRGBColorSpace
  const board = new T.Mesh(new T.PlaneGeometry(0.94, 0.59), new T.MeshBasicMaterial({ map }))
  board.position.set(0, 1.09, 0.62)
  board.rotation.set(-Math.PI / 2, 0, Math.PI)
  const edge = new T.Mesh(
    new T.BoxGeometry(0.95, 0.6, 0.04),
    new T.MeshStandardMaterial({ color: '#2c2927' }),
  )
  edge.position.z = -0.023
  board.add(edge)
  group.add(board)
}
paintBoard()
function huddle() {
  group.visible = true
  coach.pose(0.4, 1, 0, 0, kits[0].hex, false)
  for (const s of [-1, 1]) {
    actor(s < 0 ? 1 : 2, s * 0.71, 0.21, -s * 0.72, { body: [0.29, 0, 0], head: [0.35, 0, 0] })
    actor(s < 0 ? 4 : 3, s * 0.91, 1.04, -s * 1.96, { body: [0.42, 0, 0], head: [0.33, 0, 0] })
  }
  lens([0, 1.66, 2.15], [0, 1.45, 0.38], 42, -0.035)
}
function block() {
  actor(6, 8.15, 0, 0.91, {
    jump: 0.42,
    raise: 1,
    elbows: [
      [-0.03, 1.97, 0.44],
      [0.38, 2.06, 0.28],
    ],
    head: [-0.24, -0.28, 0],
    hands: [
      [-0.06, 2.44, 0.55],
      [0.25, 2.53, 0.4],
    ],
  })
  actor(3, 9.36, 0.03, -1.19, {
    jump: 0.68,
    head: [-0.35, 0, 0],
    body: [0.17, 0, 0],
    hands: [
      [-0.19, 2.54, 0.76],
      [0.65, 2.26, 0.22],
    ],
    elbows: [
      [-0.26, 2.43, 0.42],
      [0.54, 2.09, 0.1],
    ],
  })
  rock(8.68, 2.62, 0.22)
  lens([8.22, 0.42, 2.38], [8.78, 2.09, 0], 35, -0.11)
}
function post() {
  actor(4, 10, 0, -0.86, {
    body: [-0.22, 0.15, -0.1],
    head: [0.12, 0.48, 0],
    step: 0,
    vx: 3.2,
    hands: [
      [-0.14, 1.2, 0.54],
      [0.13, 1.09, 0.55],
    ],
  })
  actor(5, 10.72, -0.01, -0.88, {
    height: 1.81,
    body: [0.09, 0, 0],
    head: [-0.26, 0, 0],
    hands: [
      [-0.4, 1.68, 0.34],
      [0.04, 1.39, 0.59],
    ],
  })
  rock(9.54, 1.19, 0.38)
  lens([10.41, 1.03, 2.38], [10.12, 1.42, 0], 37, 0.08)
}

const plan = new T.Group()
world.add(plan)
function diagram(id) {
  const press = id.startsWith('press')
  const rows = id.split('_').slice(1).map(Number)
  const depth = press ? 10.8 : 5
  const start = press ? -7 : 5.8
  const pts = []
  let i = 0
  for (const [j, count] of rows.entries()) {
    const x = start + (j * depth) / (rows.length - 1)
    for (let n = 0; n < count; n++) {
      const z = (n - (count - 1) / 2) * (count === 2 ? 5.6 : 3.7)
      const a = -half + z * 0.069
      actor(i++, x, z, a, {
        body: [0.18, 0, 0],
        hands: [
          [-0.82, 1.31, 0.21],
          [0.82, 1.31, 0.21],
        ],
      })
      const base = new T.Mesh(
        new T.RingGeometry(0.65, 0.77, 40),
        new T.MeshBasicMaterial({ color: '#fffad4' }),
      )
      base.rotation.x = -half
      base.position.set(x, 0.04, z)
      plan.add(base)
      pts.push(base.position)
    }
  }
  for (const u of pts)
    for (const v of pts) {
      if (v.x <= u.x || v.x - u.x > depth / (rows.length - 1) + 0.1 || Math.abs(u.z - v.z) > 4) continue
      const dir = v.clone().sub(u)
      const len = dir.length()
      dir.normalize()
      for (let q = 1; q < len - 0.85; q += 0.55) {
        const dash = new T.Mesh(
          new T.BoxGeometry(0.31, 0.01, 0.095),
          new T.MeshBasicMaterial({ color: '#fffad4' }),
        )
        dash.position.copy(u).addScaledVector(dir, q)
        dash.rotation.y = -Math.atan2(dir.z, dir.x)
        plan.add(dash)
      }
    }
  if (press) lens([-12, 12, 0], [-1.82, 0, 0], 46)
  else lens([0, 9, 0], [7.95, 0.24, 0], 41)
}
function guard(i, x, z, a, up = false) {
  actor(i, x, z, a, {
    body: [0.23, 0, 0],
    head: [-0.2, 0, 0],
    hands: [
      [-0.73, up ? 1.88 : 1.11, 0.37],
      [0.69, 1.35, 0.37],
    ],
  })
}
function dribble(i, x, z, a, side = 1, step = 0.35) {
  actor(i, x, z, a, {
    step,
    vx: 4.45,
    body: [0.28, -side * 0.19, 0],
    head: [-0.2, side * 0.31, 0],
    hands:
      side > 0
        ? [
            [-0.55, 1.18, 0.3],
            [0.47, 0.9, 0.43],
          ]
        : [
            [-0.47, 0.9, 0.43],
            [0.55, 1.18, 0.3],
          ],
  })
  rock(
    x + Math.sin(a) * 0.43 + Math.cos(a) * side * 0.47,
    0.62,
    z + Math.cos(a) * 0.43 - Math.sin(a) * side * 0.47,
  )
}
function run(i, x, z, a, step = 0) {
  actor(i, x, z, a, { step, vx: 5.3, head: [-0.21, -0.26, 0] })
}
function call() {
  actor(0, 4, 0, 0.2, {
    step: 0.65,
    vz: 3.6,
    body: [0.05, 0, 0],
    hands: [
      [-0.38, 2.16, 0.2],
      [0.52, 0.98, 0.48],
    ],
  })
  rock(4.55, 0.84, 0.37)
  run(4, 2, -2, 0.3, 3)
  run(1, 6.1, -1, -0.25)
  lens([4.35, 0.47, 2.8], [4, 1.36, 0], 38, -0.09)
}
function box() {
  guard(3, 7, 0, 0.07, true)
  actor(6, 6.06, 0.6, 1.8, {
    body: [0.13, 0.21, 0],
    hands: [
      [0, 1.19, 0.39],
      [0.3, 1.18, 0.33],
    ],
  })
  rock(6.53, 1.12, 0.39)
  lens([6, 1.34, 2.5], [6.75, 1.29, 0.06], 41, 0.06)
}
function trap() {
  actor(6, 8, 0, 0, { body: [0, -0.3, 0], raise: 1, head: [-0.1, 0.3, 0] })
  rock(7.88, 2.19, 0.3)
  guard(2, 7.13, 0.68, 2.14, true)
  guard(4, 8.94, 0.59, -2.08, true)
  lens([8, 1.1, 3.23], [8, 1.44, 0], 39)
}
function board() {
  actor(4, 11.98, -0.05, 0.62, { jump: 0.8, raise: 1, head: [-0.22, 0, 0] })
  actor(3, 11.12, 0, 1.3, { jump: 0.49, raise: 1, head: [-0.4, 0, 0] })
  actor(9, 11.65, -0.69, -0.4, { jump: 0.41, raise: 1 })
  rock(12.21, 3.24, 0.23)
  lens([11.94, 1.46, 3.01], [11.94, 2.65, 0], 37, -0.11)
}
function switchOn() {
  run(5, 7, -1.29, half)
  run(8, 9, -1.16, -half, 3)
  actor(0, 7.57, 0.52, -0.15, {
    head: [-0.1, 0.68, 0],
    hands: [
      [-0.64, 1.41, 0.28],
      [0.99, 1.53, 0.1],
    ],
  })
  actor(3, 8.57, -0.13, 0.14, {
    head: [0, -0.65, 0],
    hands: [
      [-0.93, 1.26, 0.17],
      [0.58, 1.58, 0.25],
    ],
  })
  lens([8, 1.64, 3.25], [8.12, 1.27, 0], 36, 0.07)
}
function trail() {
  dribble(7, 0, 0, -0.12, -1)
  run(0, 0.86, -0.14, -0.24, 3.4)
  lens([0.98, 0.74, 2.98], [0.3, 1.06, 0], 42, 0.12)
}
function pick(pop) {
  dribble(0, 7, 0, -0.35, -1)
  guard(6, 7.82, -0.68, -0.24)
  if (pop)
    actor(4, 9.22, -1.31, -0.74, {
      step: 0.45,
      vx: 3,
      hands: [
        [-0.43, 1.92, 0.43],
        [0.43, 1.86, 0.43],
      ],
    })
  else
    actor(4, 7.96, 0.06, 0.47, {
      body: [0.14, 0, 0],
      hands: [
        [-0.02, 1.05, 0.29],
        [0.02, 1.12, 0.3],
      ],
    })
  lens(
    pop ? [6.77, 2.84, 3.9] : [8.88, 1.45, 3.47],
    pop ? [8.02, 1.05, -0.23] : [7.42, 1.11, 0],
    pop ? 35 : 38,
    pop ? 0.1 : -0.08,
  )
}
function iso() {
  dribble(2, 8.05, 0, 0.92, 1, 3.32)
  guard(7, 9.82, 0, -1.29)
  lens([8.88, 0.39, 3.2], [8.93, 1, 0], 40, -0.04)
}
function space() {
  dribble(1, 8, 0, 0.3, 1, 3.3)
  run(0, 6.73, -1.98, 0.11)
  run(2, 9.64, -2.45, -0.18, 2.9)
  run(8, 8.23, -3.25, 0.12)
  lens([7.08, 0.64, 3.65], [8.06, 1, -0.27], 32, 0.08)
}
function pass() {
  actor(4, 9.6, 0, 0.76, { reach: 1, head: [-0.02, 0.42, 0] })
  rock(10.41, 1.53, 0.54)
  run(0, 11.56, -0.32, -0.45, 2.8)
  guard(6, 10.84, -0.94, -0.26)
  lens([10.52, 1.85, 3.35], [10.52, 1.28, 0], 36, -0.04)
}
function weave() {
  run(1, 6.06, -0.2, 1.19, 0.1)
  run(3, 7.44, 0.66, -1.29, 3.3)
  run(2, 6.98, -1.11, 1.46, 1.9)
  lens([7.35, 2.67, 3.68], [6.89, 1.09, 0], 36, -0.08)
}
function react() {
  actor(0, 7.18, 0.55, 2.03, { reach: 1 })
  rock(8.18, 1.61, 0.15)
  actor(2, 9, -0.6, -0.89, { reach: 0.91, jump: 0.22, head: [0.06, -0.1, 0] })
  guard(7, 8.07, -1.58, 0.13, true)
  lens([7.53, 1.73, 3.15], [8.36, 1.37, 0], 32, 0.04)
}
function drive() {
  dribble(2, 7, 0, -0.12, 1)
  guard(6, 6.09, -0.27, 1.23)
  guard(5, 8, -0.51, -1.08, true)
  lens([7.75, 0.31, 2.89], [7, 1.01, 0], 42, -0.12)
}
function defense(type) {
  const press = type === 'press',
    sag = type === 'sag'
  const x = press ? 0 : 9
  dribble(6, x, 0, 0.87, -1)
  guard(2, x + (sag ? 2.53 : 1.1), 0.41, -1.55, !sag)
  if (press) {
    run(5, -1.3, -2.1, 1.23, 2.7)
    guard(0, 0, -2, -1.31)
    run(9, 2.33, -3.52, 0.88)
    guard(3, 3.22, -3.02, -1.62)
  }
  if (sag) lens([8.38, 2.73, 4.67], [10.29, 1.16, 0], 38, 0.045)
  else if (press) lens([-0.81, 4.74, 4.36], [0.41, 0.7, -1.11], 44, -0.11)
  else lens([8.58, 0.81, 2.29], [9.44, 1.11, 0], 47, -0.07)
}
function giveAndGo() {
  actor(1, 6.61, -0.62, 1.02, {
    reach: 1,
    vx: 2.4,
    step: 3.61,
    body: [0.17, 0.12, 0],
    head: [-0.17, -0.1, 0],
  })
  guard(8, 8.36, -1.45, -0.65)
  actor(0, 8.69, 0.38, 0.12, {
    step: 3.35,
    vx: 5,
    body: [0.18, -0.59, -0.1],
    head: [-0.14, -0.73, 0],
    hands: [[-0.92, 1.37, 0.23], [0.37, 1.24, -0.31]],
    elbows: [[-0.58, 1.28, 0.19], [0.36, 1.13, -0.05]],
  })
  rock(7.65, 1.34, 0.55)
  lens([7.55, 1.02, 3.67], [7.86, 1.12, 0], 37, -0.105)
}
function postUp() {
  actor(9, 11.92, -1.59, -1.53, {
    head: [-0.28, 0.32, 0],
    hands: [[-0.44, 1.42, 0.44], [0.55, 2.01, 0.21]],
  })
  actor(4, 11.25, -1.77, -1.48, {
    body: [-0.11, 0.5, -0.08],
    step: 3.62,
    vx: 2.44,
    head: [0.06, 0.54, 0],
    hands: [[-0.43, 1.15, 0.56], [-0.18, 1.27, 0.53]],
    elbows: [[-0.53, 1.08, 0.27], [0.29, 1.18, 0.34]],
  })
  rock(10.63, 1.3, -2.04)
  lens([10.04, 1.24, 0.69], [11.28, 1.54, -1.78], 40, -0.05)
}
function alleyOop() {
  actor(3, 11.97, 0.1, 0.92, {
    jump: 1.02,
    step: 0.56,
    vx: 2.4,
    body: [-0.09, -0.26, -0.12],
    head: [-0.29, 0.18, 0],
    hands: [[-0.94, 2.51, -0.08], [0.45, 3.19, 0.28]],
    elbows: [[-0.59, 2.45, -0.14], [0.46, 2.84, 0.01]],
  })
  actor(8, 11.06, -0.87, 1.05, {
    jump: 0.49,
    hands: [[-0.49, 1.99, 0.24], [0.22, 2.48, 0.48]],
    head: [-0.49, 0.12, 0],
  })
  rock(12.46, 3.37, -0.1)
  lens([11.24, 1.87, 3.64], [11.96, 2.57, 0], 33, 0.105)
}
function crashGlass() {
  actor(4, 11.31, -0.18, 1.57, {
    jump: 0.75, raise: 1, head: [-0.63, 0, 0],
    hands: [[-0.29, 2.8, 0.55], [0, 2.76, 0.49]],
  })
  actor(2, 11.02, 1.23, 2.23, {
    jump: 0.41,
    head: [-0.57, 0.21, 0],
    hands: [[-0.62, 1.56, -0.09], [0.51, 2.51, 0.36]],
  })
  actor(3, 11.58, -1.13, 0.56, {
    jump: 0.56,
    head: [-0.75, 0, 0],
    hands: [[-0.46, 2.63, 0.41], [0.49, 2.11, 0.06]],
  })
  actor(9, 12, 0.61, -2.17, { jump: 0.44, raise: 1, head: [-0.36, 0, 0] })
  rock(11.93, 3.29, 0.02)
  lens([12.46, 5.87, 0.07], [11.81, 2.24, 0], 44, -0.1)
}
function getBack() {
  dribble(7, 0.87, -1.21, -1.29, -1)
  run(6, 0.24, -3.9, -1.21, 2.9)
  run(2, -3.33, -2.59, -1.29, 3.2)
  actor(0, -1.84, 0.12, -1.21, {
    step: 2.62,
    vx: 5.41,
    body: [0.37, 0.48, 0.05],
    head: [-0.27, 1.03, 0],
    hands: [[-0.32, 0.99, -0.15], [0.23, 1.44, 0.72]],
    elbows: [[-0.26, 1.14, -0.28], [0.38, 1.15, 0.28]],
  })
  lens([-2.21, 1.57, 4.45], [-1.21, 1, -0.78], 36, -0.12)
}
function drawItUp() {
  huddle()
  // The marker runs from the coach's hand to the cut on the whiteboard.
  const marker = new T.Group()
  const tip = new T.Vector3(0, 1.095, 0.627)
  const axis = new T.Vector3(0.196, 1.23, 0.502).sub(tip)
  for (const [lo, hi, radius, color] of [
    [0, 0.027, 0.009, '#213764'],
    [0.027, 0.333, 0.02, '#e7e6d9'],
    [0.333, 0.37, 0.023, '#1648a4'],
  ]) {
    const segment = new T.Mesh(
      new T.CylinderGeometry(radius, radius, hi - lo, 12),
      new T.MeshStandardMaterial({ color }),
    )
    segment.position.y = (hi + lo) / 2
    marker.add(segment)
  }
  marker.position.copy(tip)
  marker.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), axis.normalize())
  plan.add(marker)
  lens([0.34, 2.08, 0.206], [0, 1.09, 0.623], 36, 0.29)
}
const shots = {
  give_and_go: giveAndGo,
  post_up: postUp,
  alley_oop: alleyOop,
  crash_the_glass: crashGlass,
  get_back: getBack,
  draw_it_up: drawItUp,
  green_light: () => {
    actor(1, 5, 0, 1.22, { jump: 0.54, raise: 1, head: [-0.27, 0, 0] })
    rock(5.6, 2.89, 0.21)
    guard(6, 6.8, -0.88, -1.1, true)
    lens([5.24, 0.76, 3.32], [5.45, 2.13, 0], 39, -0.08)
  },
  box_out: () => {
    actor(3, 11.28, 0, 1.72, { body: [0.27, -0.35, 0], head: [-0.59, -0.24, 0],
      hands: [[-0.72, 1.06, -0.25], [0.73, 1.03, -0.23]] })
    actor(9, 10.58, 0, 1.44, { head: [-0.5, 0, 0], raise: 0.85 })
    rock(11.8, 2.64, 0.18)
    lens([12.28, 0.75, 3.17], [11.18, 1.57, 0], 46, 0.08)
  },
  backdoor: () => {
    run(2, 10.96, -0.14, 1.11, 1.5)
    guard(7, 9.53, -0.88, -1.31)
    actor(0, 7.2, -0.24, 1.42, { reach: 1 })
    rock(9.12, 1.73, 0.46)
    lens([13.36, 2.41, 3.6], [10.39, 1.15, -0.08], 35, -0.07)
  },
  safe_hands: () => {
    actor(0, 6, 0, 0.42, { body: [0.19, 0.26, 0], head: [-0.23, -0.18, 0],
      hands: [[-0.14, 1.27, 0.54], [0.15, 1.25, 0.55]] })
    rock(6.22, 1.19, 0.52)
    guard(6, 5.21, 0.25, 1.05, true)
    lens([6.85, 1.08, 2.13], [5.96, 1.31, 0.1], 32, -0.13)
  },
  reset: huddle,
  three_and_d: block,
  weak_link: post,
  interim_point_guard: call,
  the_box: box,
  shut_down: trap,
  paint_bullies: board,
  switch_on: switchOn,
  chauffeur: trail,
  pick_and_roll: () => pick(false),
  pick_and_pop: () => pick(true),
  isolation: iso,
  space_and_pace: space,
  princeton: pass,
  motion: weave,
  read_and_react: react,
  dribble_drive: drive,
  pressure_man: () => defense('man'),
  pressure_man_press: () => defense('press'),
  sagging_man: () => defense('sag'),
}
const prints = []
window.picture = (id) => {
  for (const rig of rigs) rig(null)
  ball.visible = group.visible = false
  plan.clear()
  if (/^(zone|press)_/.test(id)) diagram(id)
  else shots[id]()
  renderer.render(world, camera)
  const c = canvas(600, 400)
  c.imageSmoothingQuality = 'high'
  c.filter = 'grayscale(42%)'
  c.drawImage(renderer.domElement, 0, 0, 600, 400)
  c.filter = 'none'
  const shade = c.createRadialGradient(300, 192, 92, 300, 192, 365)
  shade.addColorStop(0, '#100a1900')
  shade.addColorStop(1, '#0c071c8a')
  c.fillStyle = shade
  c.fillRect(0, 0, 600, 400)
  prints.push(c.canvas)
  return c.canvas.toDataURL('image/webp', 0.9)
}
window.contactSheet = () => {
  const cols = prints.length > 3 ? 4 : 1
  const w = cols === 1 ? 600 : 342,
    h = w / 1.5
  const c = canvas(w * cols, h * Math.ceil(prints.length / cols))
  prints.forEach((p, i) => c.drawImage(p, (i % cols) * w, Math.floor(i / cols) * h, w, h))
  return c.canvas.toDataURL()
}
