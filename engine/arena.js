import { setPhotographer } from './cinema.js'
import { identity } from './teams.js'
const defaultKit = identity()
import * as T from 'three'
import { clamp, catalog } from './game.js'
import { court } from './officials.js'
export const teal = '#13f0d2',
  orange = '#ff5429'
const V = T.Vector3,
  pi = Math.PI
const box = new T.BoxGeometry(),
  sphere = new T.SphereGeometry(1, 12, 9)
const mats = new Map()
function mat(color, lit = true) {
  if (color.isMaterial) return color
  const key = color + lit
  if (!mats.has(key))
    mats.set(
      key,
      lit ? new T.MeshStandardMaterial({ color, roughness: 0.82 }) : new T.MeshBasicMaterial({ color }),
    )
  return mats.get(key)
}
function add(root, obj, x = 0, y = 0, z = 0) {
  root.add(obj)
  obj.position.set(x, y, z)
  return obj
}
function shape(root, geo, c, x, y, z, a = 1, b = 1, d = 1, lit = true) {
  const m = add(root, new T.Mesh(geo, mat(c, lit)), x, y, z)
  m.scale.set(a, b, d)
  return m
}
const block = (r, c, ...args) => shape(r, box, c, ...args)
const oval = (r, c, ...args) => shape(r, sphere, c, ...args)
function ring(r, c, x, y, z, radius, tube, angle = pi / 2) {
  const m = shape(r, new T.TorusGeometry(radius, tube, 7, 40), c, x, y, z)
  m.rotation.x = angle
  return m
}
function texture(w, h, fn) {
  const cv = document.createElement('canvas')
  cv.width = w
  cv.height = h
  fn(cv.getContext('2d'), w, h)
  const map = new T.CanvasTexture(cv)
  map.colorSpace = T.SRGBColorSpace
  map.anisotropy = 8
  return map
}
function face(root, map, x, y, z, w, h, angle = 0) {
  const m = shape(
    root,
    new T.PlaneGeometry(w, h),
    new T.MeshBasicMaterial({ map, transparent: true, depthWrite: false }),
    x,
    y,
    z,
  )
  m.rotation.y = angle
  return m
}
function gradient(ctx, x, y, r, colors) {
  const g = ctx.createRadialGradient(x, y, 0, x, y, r)
  for (const [v, c] of colors) g.addColorStop(v, c)
  ctx.fillStyle = g
  ctx.fillRect(x - r, y - r, r * 2, r * 2)
}
function hardwood(ctx, w, h, kit = defaultKit) {
  ctx.resetTransform()
  const letters = kit.name.toUpperCase().split('').join(' ')
  const c = ctx
  let seed = 277
  const rand = () => (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  c.translate(w / 2, h / 2)
  c.scale(w / 32, h / 18)
  c.fillStyle = '#29292b'
  c.fillRect(-16, -9, 32, 18)
  c.fillStyle = '#242426'
  c.fillRect(-15.15, -8.1, 30.3, 16.2)
  c.save()
  c.beginPath()
  c.rect(-14.25, -7.62, 28.5, 15.24)
  c.clip()
  c.fillStyle = '#985331'
  c.fillRect(-15, -8, 30, 16)
  for (let z = -7.62; z < 7.62; z += 0.18) {
    for (let x = -17 - rand() * 2; x < 14.3; ) {
      const width = 1.4 + rand() * 2.5
      c.fillStyle = 'hsl(' + (33 + rand() * 3) + ' 59% ' + (68 + rand() * 7) + '%)'
      c.fillRect(x, z, width - 0.005, 0.176)
      for (let j = 0; j < 14; j++) {
        c.fillStyle = rand() < 0.5 ? '#fff6ca26' : '#60220413'
        c.fillRect(x + rand() * width, z + rand() * 0.16, 0.03 + rand() * 0.47, rand() * 0.012)
      }
      x += width
    }
  }
  const line = (x, z, a, b) => {
    c.beginPath()
    c.moveTo(x, z)
    c.lineTo(a, b)
    c.stroke()
  }
  const arc = (x, z, r, start = 0, end = 2 * pi, fill = false) => {
    c.beginPath()
    c.arc(x, z, r, start, end)
    if (fill) c.fill()
    else c.stroke()
  }
  c.lineWidth = court.stripe
  for (const side of [-1, 1]) {
    c.save()
    c.scale(side, 1)
    const angle = Math.asin(court.corner / court.radius)
    // Start on the far sideline, follow the inside of the arc, then exit along the near corner.
    c.beginPath()
    c.moveTo(14.25, -court.corner)
    c.arc(court.rim, 0, court.radius, pi + angle, pi - angle, true)
    c.lineTo(14.25, court.corner)
    c.fillStyle = '#99401730'
    c.fill()
    c.strokeStyle = '#252527'
    c.lineWidth = 0.08
    c.stroke()
    c.strokeStyle = '#fff8e8'
    c.lineWidth = court.stripe
    c.fillStyle = '#19191a'
    arc(8.45, 0, 1.83, 0, pi * 2, true)
    c.fillStyle = '#49494c'
    c.fillRect(8.45, -2.45, 5.8, 4.9)
    c.fillStyle = '#828285'
    c.fillRect(8.45, -2.45, 5.8, 0.17)
    c.fillRect(8.45, 2.28, 5.8, 0.17)
    c.strokeRect(8.45, -2.45, 5.8, 4.9)
    arc(8.45, 0, 1.83, pi * 0.5, 1.5 * pi)
    c.setLineDash([0.21, 0.17])
    arc(8.45, 0, 1.83, -pi / 2, pi / 2)
    c.setLineDash([])
    arc(12.65, 0, 1.25, pi / 2, pi * 1.5)
    for (let z of [1, -1]) {
      line(12.65, z * 1.25, 13.2, z * 1.25)
      for (const x of [9.55, 10.45, 11.35, 12.25]) line(x, z * 2.45, x, z * 2.68)
      line(5.2, z * 7.6, 5.2, z * 7.23)
    }
    c.restore()
    c.save()
    c.translate(side * 14.62, 0)
    c.rotate((-side * pi) / 2)
    c.fillStyle = '#e9efdd'
    c.font = '800 .54px barlow-condensed'
    c.textAlign = 'center'
    c.fillText(letters, 0, 0.16)
    c.restore()
  }
  c.strokeStyle = '#fff8df'
  c.lineWidth = 0.075
  c.strokeRect(-14.2, -7.58, 28.4, 15.16)
  line(0, -7.6, 0, 7.6)
  c.strokeStyle = '#28282a'
  line(0, -7.57, 0, 7.57)
  c.fillStyle = '#19191b'
  arc(0, 0, 2.32, 0, 2 * pi, true)
  c.strokeStyle = '#29292b'
  c.lineWidth = 0.035
  arc(0, 0, 2.44)
  c.strokeStyle = '#a3a3a5'
  c.lineWidth = 0.045
  arc(0, 0, 2.21)
  c.save()
  c.fillStyle = kit.hex
  c.strokeStyle = kit.ink
  c.scale(0.085, 0.085)
  c.translate(-21, -21)
  const logo = new Path2D(kit.path)
  c.lineWidth = 0.95
  c.stroke(logo)
  c.fill(logo, 'evenodd')
  c.restore()
  c.fillStyle = '#2a2929'
  c.textAlign = 'center'
  c.font = 'italic 800 .43px barlow-condensed'
  for (const x of [-5, 5]) c.fillText(letters + '    /    B C', x, 6.98)
  for (const x of [-9, 0, 9])
    gradient(c, x, -4, 5, [
      [0, '#fffad847'],
      [1, '#ffe2b000'],
    ])
  for (let i = 0; i < 2500; i++) {
    const x = rand() * 29 - 14.5,
      z = rand() * 3 - 7.6
    c.fillStyle = 'rgba(255,255,255,' + rand() * 0.13 + ')'
    c.fillRect(x, z, rand() * 0.35, 0.012)
  }
  c.restore()
  c.fillStyle = '#242426'
  c.fillRect(-16, 7.65, 32, 1.35)
  c.fillStyle = '#929294'
  c.fillRect(-15, 7.72, 30, 0.055)
  c.textAlign = 'center'
  c.font = 'italic 800 .47px barlow-condensed'
  c.fillStyle = '#fffae9'
  c.fillText(letters + '     A R E N A', 0, 8.29)
  c.strokeStyle = '#929294'
  c.lineWidth = 0.06
  c.strokeRect(-14.95, -8.22, 29.9, 17.1)
}
export function arena(root) {
  const floor = shape(
    root,
    new T.PlaneGeometry(32, 18),
    new T.MeshStandardMaterial({ map: texture(4096, 2304, hardwood), roughness: 0.53, metalness: 0.06 }),
    0,
    0,
    0,
  )
  floor.rotation.x = -pi / 2
  block(root, '#29292b', 0, -0.26, 0, 60, 0.5, 40)
  const boards = (panels) =>
    texture(panels * 512, 128, (c, w, h) => {
      for (let i = 0; i < panels; i++) {
        c.fillStyle = i % 2 ? '#98989a' : '#212123'
        c.fillRect(i * 512, 0, 512, 128)
        c.fillStyle = i % 2 ? '#181819' : '#dedede'
        c.textAlign = 'center'
        c.font = 'italic 800 78px barlow-condensed'
        c.fillText(i % 2 ? '///  HOOPS' : 'PLAYBOOK', i * 512 + 256, 92)
      }
      c.fillStyle = '#0003'
      for (let j = 0; j < h; j += 4) c.fillRect(0, j, w, 1)
    })
  const sidelineBoards = boards(8),
    endBoards = boards(6)
  const endX = 16.8,
    sideZ = 11.8,
    depth = 0.45,
    faceOffset = depth / 2 + 0.015
  let seed = 7
  const rand = () => (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  for (const side of [0, 1, -1]) {
    const stand = add(root, new T.Group(), side * endX, 0, side ? 0 : -sideZ)
    stand.rotation.y = (-side * pi) / 2
    // The end boards butt against the rear wall. Meet both display faces at the inner corner.
    const wallLength = side ? 2 * sideZ - depth : 2 * endX + depth
    const screenLength = 2 * ((side ? sideZ : endX) - faceOffset)
    block(stand, '#222224', 0, 0.45, 0, wallLength, 0.95, depth)
    face(stand, side ? endBoards : sidelineBoards, 0, 0.48, faceOffset, screenLength, 0.86)
    for (const y of [0.025, 0.93]) block(stand, '#767679', 0, y, faceOffset, screenLength, 0.05, 0.03, false)
    const count = 10 * 62
    const torsos = add(stand, new T.InstancedMesh(box, mat('#ffffff'), count))
    const heads = add(stand, new T.InstancedMesh(sphere, mat('#ffffff'), count))
    const temp = new T.Object3D()
    let n = 0
    for (let j = 0; j < 10; j++) {
      block(stand, '#232326', 0, j * 0.52, -j * 0.84 - 1.4, side ? 2 * sideZ : 36, 0.74, 1.25)
      for (let i = 0; i < 62; i++) {
        if (i % 14 === 0 || rand() < 0.05) continue
        const x = (i - 31) * 0.56 + rand() * 0.08,
          y = j * 0.52 + 0.78 + rand() * 0.22,
          z = -j * 0.84 - 1.37
        if (side && Math.abs(x) > sideZ - 0.3) continue
        temp.position.set(x, y, z)
        temp.scale.set(0.42, 0.64, 0.37)
        temp.rotation.z = rand() * 0.28 - 0.14
        temp.updateMatrix()
        torsos.setMatrixAt(n, temp.matrix)
        torsos.setColorAt(
          n,
          new T.Color(
            ['#444448', '#656574', '#62675a', '#202024', '#ad6653', '#d4d5d1', '#29292b', '#393941'][
              Math.floor(rand() * 8)
            ],
          ).multiplyScalar(0.67),
        )
        temp.position.y += 0.42
        temp.scale.set(0.16, 0.195, 0.16)
        temp.updateMatrix()
        heads.setMatrixAt(n, temp.matrix)
        heads.setColorAt(
          n,
          new T.Color(['#723d32', '#b87856', '#e8ad78', '#543a32'][Math.floor(rand() * 4)]).multiplyScalar(
            0.54,
          ),
        )
        n++
      }
    }
    heads.count = torsos.count = n
  }
  let current = defaultKit
  return (kit = defaultKit) => {
    if (current.logo === kit.logo && current.color === kit.color) return
    current = kit
    const map = floor.material.map,
      cv = map.image
    hardwood(cv.getContext('2d'), cv.width, cv.height, kit)
    map.needsUpdate = true
  }
}
export function hoop(root, s) {
  const rim = add(root, new T.Group(), s * 12.65, 0, 0)
  rim.rotation.y = s === 1 ? 0 : pi
  block(rim, '#1b1b1d', 2.72, 0.83, 0, 1.2, 1.69, 1.25)
  block(rim, '#636366', 2.1, 0.87, 0, 0.06, 1.24, 1.14)
  block(rim, '#414143', 2.64, 1.98, 0, 0.33, 2.64, 0.47)
  block(rim, '#343436', 1.57, 3.21, 0, 2.34, 0.19, 0.26)
  const glass = new T.MeshPhysicalMaterial({
    color: '#bce6f4',
    transparent: true,
    opacity: 0.22,
    depthWrite: false,
  })
  block(rim, glass, 0.43, 3.48, 0, 0.05, 1.18, 1.93)
  for (const [h, w, y, c] of [
    [1.18, 1.93, 3.48, '#ddeaf2'],
    [0.48, 0.66, 3.29, '#ffffff'],
  ]) {
    for (const a of [-1, 1]) {
      block(rim, c, 0.37, y + (a * h) / 2, 0, 0.066, 0.049, w)
      block(rim, c, 0.37, y, (a * w) / 2, 0.066, h, 0.045)
    }
  }
  block(rim, '#ff5326', 0.29, 3.05, 0, 0.21, 0.07, 0.13)
  ring(rim, '#ff471c', 0, 3.05, 0, 0.242, 0.038)
  const net = add(rim, new T.Group(), 0, 3.04, 0)
  const lines = []
  for (let i = 0; i < 12; i++)
    for (const dir of [-1, 1]) {
      for (let j = 0; j < 5; j++) {
        for (const t of [j, j + 1]) {
          const a = (i * pi) / 6 + (dir * t * pi) / 12,
            r = 0.24 - 0.02 * t
          lines.push(r * Math.sin(a), -0.086 * t, r * Math.cos(a))
        }
      }
    }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(lines, 3))
  net.add(new T.LineSegments(geo, new T.LineBasicMaterial({ color: '#fffcef' })))
  return net
}
const limbGeo = new T.CylinderGeometry(0.8, 1, 1, 10)
const shadowMap = texture(128, 128, (c) =>
  gradient(c, 64, 64, 64, [
    [0, '#160c1ac9'],
    [0.5, '#190d1d70'],
    [1, '#130d1c00'],
  ]),
)
function limb(r, color) {
  return shape(r, limbGeo, color, 0, 0, 0)
}
const up = new V(0, 1, 0),
  tmp = new V()
function span(obj, a, b, r) {
  obj.position.copy(a).lerp(b, 0.5)
  tmp.subVectors(b, a)
  obj.scale.set(r, tmp.length() + 0.022, r)
  obj.quaternion.setFromUnitVectors(up, tmp.normalize())
}
function portraits(renderer, busts) {
  const cache = new Map(),
    size = 96
  const scene = new T.Scene()
  scene.background = new T.Color('#282726')
  const camera = new T.OrthographicCamera(-0.31, 0.31, 0.31, -0.31, 0.1, 4)
  camera.position.set(0, 0.835, 2)
  scene.add(new T.HemisphereLight('#fffaf4', '#ffe4cc', 1.8))
  add(scene, new T.DirectionalLight('#fff2e2', 2.05), 2, 4, 5)
  add(scene, new T.DirectionalLight('#cceeff', 2.8), -3, 2, -2)
  const target = new T.WebGLRenderTarget(size, size, { samples: 4 })
  target.texture.colorSpace = T.SRGBColorSpace
  const pixels = new Uint8Array(size * size * 4)
  const cv = document.createElement('canvas')
  cv.width = cv.height = size
  const ctx = cv.getContext('2d'),
    data = ctx.createImageData(size, size)
  return (look, team) => {
    const key = look + team.hex
    if (cache.has(key)) return cache.get(key)
    const { model, shirt, accent } = busts[look]
    shirt.color.set(team.hex)
    accent.color.set(team.ink)
    model.rotation.y = 0.15
    scene.add(model)
    renderer.setRenderTarget(target)
    renderer.render(scene, camera)
    renderer.readRenderTargetPixels(target, 0, 0, size, size, pixels)
    renderer.setRenderTarget(null)
    scene.remove(model)
    const stride = size * 4
    for (let y = 0; y < size; y++)
      data.data.set(pixels.subarray(y * stride, (y + 1) * stride), (size - y - 1) * stride)
    ctx.putImageData(data, 0, 0)
    const src = cv.toDataURL()
    cache.set(key, src)
    return src
  }
}
export function player(root, i, team, busts) {
  const g = add(root, new T.Group())
  const shadow = face(root, shadowMap, 0, 0.021, 0, 1.7, 1.09)
  shadow.rotation.x = -pi / 2
  const kit = new T.MeshStandardMaterial({ roughness: 0.82 }),
    trim = kit.clone()
  const skin = [
    '#9d5030',
    '#f1b885',
    '#693622',
    '#b5683d',
    '#6f3c2c',
    '#c27a4a',
    '#6c341f',
    '#e1a878',
    '#7b4433',
    '#995333',
  ][i % 10]
  const core = add(g, new T.Group())
  const torso = shape(core, new T.CylinderGeometry(0.293, 0.207, 0.575, 14), kit, 0, 0.305, 0, 1, 1, 0.7)
  oval(core, kit, 0, 0.545, 0, 0.286, 0.11, 0.182)
  oval(core, trim, 0, 0.626, 0, 0.15, 0.035, 0.126)
  oval(core, skin, 0, 0.66, 0, 0.109, 0.135, 0.105)
  const head = add(core, new T.Group(), 0, 0.852, 0.026)
  oval(head, skin, 0, 0, 0, 0.163, 0.206, 0.179)
  for (const s of [-1, 1]) {
    oval(head, skin, s * 0.16, -0.015, 0, 0.034, 0.05, 0.034)
    oval(head, '#2d1919', s * 0.067, 0.005, 0.163, 0.018, 0.018, 0.012)
    block(head, '#251915', s * 0.071, 0.045, 0.156, 0.061, 0.019, 0.015)
    block(core, trim, s * 0.239, 0.292, 0, 0.036, 0.56, 0.12).rotation.z = -s * 0.137
  }
  oval(head, skin, 0, -0.042, 0.172, 0.028, 0.033, 0.031)
  if (i % 4 === 1 || i === 4) oval(head, '#251818', 0, -0.128, 0.034, 0.145, 0.105, 0.15)
  const hair = i === 1 ? '#b97739' : '#23191f'
  oval(head, hair, 0, 0.103, -0.019, 0.179, 0.128, 0.19)
  if (i % 3 === 0 || i === 2) {
    for (let k = 0; k < 9; k++)
      oval(
        head,
        hair,
        Math.cos(k * 0.7) * 0.122,
        0.166 + Math.sin(k * 4) * 0.026,
        Math.sin(k * 0.7) * 0.13,
        0.078,
        0.082,
        0.079,
      )
    oval(head, hair, 0, 0.185, 0, 0.148, 0.117, 0.148)
  }
  if (i % 3 === 1 || i === 3) ring(head, kit, 0, 0.088, 0, 0.169, 0.029)
  oval(core, trim, 0, 0.036, 0, 0.23, 0.072, 0.167)
  oval(core, kit, 0, -0.061, 0, 0.245, 0.13, 0.164)
  // Capture the same face and uniform before adding the number decals.
  const model = core.clone(),
    shirt = kit.clone(),
    accent = trim.clone()
  model.traverse((obj) => {
    if (obj.material === kit) obj.material = shirt
    if (obj.material === trim) obj.material = accent
  })
  busts[i] = { model, shirt, accent }
  const labels = []
  for (const s of [-1, 1]) {
    const label = shape(
      core,
      new T.CylinderGeometry(0.287, 0.235, 0.354, 18, 1, true, -0.578, 1.156),
      new T.MeshBasicMaterial({ transparent: true, depthWrite: false }),
      0,
      0.353,
      0,
      1,
      1,
      0.717,
    )
    if (s < 0) label.rotation.y = pi
    labels.push(label)
  }
  let jersey = ''
  const legs = [],
    arms = []
  for (const s of [-1, 1]) {
    legs.push({
      thigh: limb(g, skin),
      shorts: limb(g, kit),
      hem: limb(g, trim),
      shin: limb(g, i % 3 === 1 ? trim : skin),
      sock: limb(g, '#fffcf2'),
      shoe: oval(g, i % 2 ? '#faf7ed' : trim, 0, 0, 0, 0.108, 0.089, 0.195),
      sole: oval(g, i % 2 ? trim : '#fff8ed', 0, 0, 0, 0.112, 0.047, 0.211),
      knee: oval(g, skin, 0, 0, 0, 0.097, 0.094, 0.095),
    })
    const col = i % 2 === 0 && s === -1 ? trim : skin
    arms.push({
      upper: limb(g, col),
      lower: limb(g, col),
      hand: oval(g, skin, 0, 0, 0, 0.065, 0.09, 0.059),
      shoulder: oval(g, col, 0, 0, 0, 0.108, 0.117, 0.114),
      band: limb(g, '#fff6e3'),
      joint: oval(g, col, 0, 0, 0, 0.075, 0.075, 0.075),
    })
  }
  g.traverse((m) => {
    if (m.isMesh && !m.material.transparent) m.castShadow = true
  })
  return (p, game, pose = null) => {
    if (!p) {
      g.visible = shadow.visible = false
      return
    }
    g.visible = shadow.visible = true
    const club = game.kits[Number(team)]
    const tag = p.n + club.name + club.hex
    if (jersey !== tag) {
      kit.color.set(club.hex)
      trim.color.set(club.ink)
      labels[0].material.map?.dispose()
      jersey = tag
      const map = texture(128, 144, (c, w) => {
        c.fillStyle = club.ink
        c.textAlign = 'center'
        c.font = '800 34px barlow-condensed'
        c.fillText(club.name.toUpperCase(), w / 2, 33, 120)
        c.font = '800 113px barlow-condensed'
        c.fillText(p.n, w / 2, 128)
      })
      for (const label of labels) {
        label.material.map = map
        label.material.needsUpdate = true
      }
    }
    const t = p.step,
      run = clamp(Math.hypot(p.vx, p.vz) / 5, 0, 1),
      scale = p.height / 2.03
    const holding = game.holder === p,
      defense = !p.seat && !game.huddle && p.team !== game.side && game.stage !== 'tip'
    const idle = Math.sin(game.time * 3.9 + p.i) * 0.012
    const seat = p.seat || 0
    const finish = game.dunk?.p === p && game.dunk.t ? game.dunk : null
    const w = finish?.blend || 0
    const hip =
      0.925 -
      seat * 0.32 +
      idle -
      0.054 * run * Math.abs(Math.sin(t)) -
      0.064 * (defense ? 1 : 0) +
      p.jump -
      0.094 * (game.stage === 'load' && holding && !game.dunk ? 1 : 0) -
      (finish?.dip || 0) / scale
    g.position.set(p.x, 0, p.z)
    g.rotation.y = p.angle
    g.scale.setScalar(scale)
    shadow.position.set(p.x, 0.012, p.z)
    shadow.material.opacity = 0.77 - p.jump * 0.57
    core.position.y = hip
    core.rotation.x = (defense ? 0.17 : 0.074) + run * 0.17 - p.raise * 0.23
    core.rotation.y = Math.sin(t) * run * 0.115
    core.rotation.z = -Math.cos(t) * run * 0.046
    if (pose) {
      head.rotation.set(...(pose.head || [0, 0, 0]))
      if (pose.body) core.rotation.set(...pose.body)
    }
    if (finish) {
      core.rotation.x = blend(core.rotation.x, 0.92 * finish.dip - 0.105 * p.jump, w)
      core.rotation.z *= 1 - w
      core.rotation.y *= 1 - w
    }
    for (let j = 0; j < 2; j++) {
      const s = j ? 1 : -1,
        leg = legs[j],
        arm = arms[j],
        phase = t + pi * j
      const stride = Math.cos(phase) * run
      const foot = new V(
        s * (0.244 - run * 0.106),
        0.094 + Math.max(0, Math.sin(phase)) * run * 0.28 + p.jump * (j ? 0.95 : 1.17),
        stride * 0.439 + s * 0.095 * (1 - run) - p.jump * 0.24,
      )
      if (finish) {
        const swing = smooth((finish.t - 0.48) / 0.48)
        const tuck = Math.sin(Math.PI * clamp((finish.t - 0.22) / 0.88, 0, 1))
        foot.lerp(
          new V(
            s * (0.19 + tuck * 0.07),
            0.094 + p.jump + tuck * (j ? 0.17 : 0.26),
            s * 0.105 + tuck * (swing * 0.83 - 0.46),
          ),
          w,
        )
      }
      const thigh = new V(s * 0.132, hip - 0.018, 0),
        knee = thigh.clone().lerp(foot, 0.51)
      knee.z += Math.sqrt(Math.max(0.008, 0.224 - thigh.distanceToSquared(foot) * 0.25)) * 0.82
      knee.x += s * 0.033
      foot.z += (0.49 - foot.z) * seat
      knee.z += (0.43 - knee.z) * seat
      knee.y += (0.54 - knee.y) * seat
      span(leg.thigh, thigh, knee, 0.122)
      span(leg.shorts, thigh, thigh.clone().lerp(knee, 0.66), 0.154)
      span(leg.hem, thigh.clone().lerp(knee, 0.59), thigh.clone().lerp(knee, 0.68), 0.15)
      leg.knee.position.copy(knee)
      span(leg.shin, knee, foot, 0.096)
      span(leg.sock, knee.clone().lerp(foot, 0.57), foot, 0.09)
      leg.shoe.position.copy(foot)
      leg.shoe.position.z += 0.06
      leg.sole.position.copy(leg.shoe.position)
      leg.sole.position.y -= 0.054
      const shoulder = new V(
        s * 0.269,
        hip + 0.536,
        0.54 * Math.sin(core.rotation.x) - s * core.rotation.y * 0.2,
      )
      let hand = new V(s * 0.36, hip + 0.049 + Math.abs(stride) * 0.22, 0.18 - stride * 0.35)
      hand.lerp(new V(s * 0.22, 0.645, 0.465), seat)
      if (defense) {
        hand.x += s * 0.39 * (1 - run)
        hand.y += 0.28 * (1 - run)
      }
      if (holding && j) {
        const h = clamp(game.ball.y + 0.13, hip + 0.015, hip + 0.43)
        hand.set(0.387, h, 0.4)
      }
      hand.lerp(new V(s * 0.122, hip + 0.47, 0.717), p.reach)
      hand.lerp(new V(s * 0.102, hip + 1.265, 0.34), p.raise)
      if (pose?.hands?.[j]) hand.set(...pose.hands[j])
      if (finish) {
        const t = finish.t,
          grab = smooth((t - 0.62) / 0.12)
        const target = game.ball
        const forward = (target.x - p.x) * finish.x + (target.z - p.z) * finish.z
        const lateral = (target.x - p.x) * finish.z - (target.z - p.z) * finish.x
        const rimGrip = (finish.rim - p.x) * finish.x - p.z * finish.z - 0.185
        const release = smooth((t - 0.84) / 0.235)
        const aim = new V(
          blend(lateral + s * 0.144, s * 0.157, grab),
          blend(
            target.y - 0.015,
            3.066 -
              (game.made
                ? 0.126 * Math.sin(Math.max(0, t - 0.72) * 39) * Math.exp(-Math.max(0, t - 0.72) * 8)
                : 0),
            grab,
          ),
          blend(forward - 0.04, rimGrip, grab),
        ).multiplyScalar(1 / scale)
        aim.lerp(new V(s * 0.48, hip + 0.21, 0.34), release)
        hand.lerp(aim, smooth(t / 0.18) * w)
      }
      const elbow = shoulder.clone().lerp(hand, 0.496)
      elbow.x += s * 0.083
      elbow.z += -0.154 * (1 - p.raise) + 0.186 * p.raise
      elbow.y -= 0.093 * (1 - p.raise)
      if (pose?.elbows?.[j]) elbow.set(...pose.elbows[j])
      if (finish) {
        const length = shoulder.distanceTo(hand)
        const extension = Math.sqrt(Math.max(0, 0.415 ** 2 - (length * 0.5) ** 2))
        const axis = hand.clone().sub(shoulder).normalize()
        const bend = new V(s * 0.62, -axis.z, axis.y)
        bend.addScaledVector(axis, -bend.dot(axis)).normalize()
        elbow.lerp(shoulder.clone().lerp(hand, 0.5).addScaledVector(bend, extension), w)
      }
      arm.shoulder.position.copy(shoulder)
      arm.hand.position.copy(hand)
      arm.joint.position.copy(elbow)
      span(arm.upper, shoulder, elbow, 0.097)
      span(arm.lower, elbow, hand, 0.075)
      span(arm.band, elbow.clone().lerp(hand, 0.71), elbow.clone().lerp(hand, 0.84), 0.069)
    }
  }
}
const blend = (a, b, t) => a + (b - a) * t
const smooth = (t) => {
  t = clamp(t, 0, 1)
  return t * t * (3 - 2 * t)
}
export function official(root, number, coach = false, clipboard = coach) {
  const g = add(root, new T.Group())
  const cloth = coach ? '#222d40' : '#131721',
    shirt = coach ? cloth : '#bbbfc5'
  const legs = [],
    arms = [],
    skin = ['#904625', '#724230', '#d7935b', '#aa5c32', '#edb47b'][number]
  const shade = face(g, shadowMap, 0, 0.015, 0, 1.33, 0.95)
  shade.rotation.x = -pi / 2
  shape(g, new T.CylinderGeometry(0.289, 0.213, 0.565, 10), shirt, 0, 1.19, 0, 1, 1, 0.73)
  oval(g, skin, 0, 1.68, 0, 0.164, 0.218, 0.166)
  oval(g, number === 0 || number === 4 ? '#737078' : '#181319', 0, 1.81, -0.014, 0.174, 0.112, 0.178)
  for (const s of [-1, 1]) {
    oval(g, '#271d1b', s * 0.065, 1.69, 0.15, 0.019, 0.016, 0.014)
    const thigh = limb(g, cloth),
      shin = limb(g, cloth)
    const shoe = oval(g, '#131924', s * 0.17, 0.084, 0.06, 0.094, 0.076, 0.172)
    legs.push({ thigh, shin, shoe })
    oval(g, shirt, s * 0.252, 1.386, 0, 0.105, 0.117, 0.116)
    arms.push({
      upper: limb(g, shirt),
      lower: limb(g, coach ? cloth : skin),
      hand: oval(g, skin, 0, 0, 0, 0.066, 0.083, 0.062),
    })
    if (!coach) block(g, cloth, s * 0.219, 1.18, 0, 0.056, 0.53, 0.206)
  }
  const cap = oval(
    g,
    number === 0 || number === 4 ? '#737078' : '#181319',
    0,
    1.81,
    -0.014,
    0.176,
    0.114,
    0.18,
  )
  const glasses = add(g, new T.Group(), 0, 1.69, 0.155)
  block(glasses, '#15141a', 0, 0, 0, 0.29, 0.041, 0.02)
  const beard = oval(g, '#472621', 0, 1.56, 0.042, 0.153, 0.122, 0.127)
  glasses.visible = beard.visible = false
  let board
  if (coach) {
    block(g, '#f6ede4', 0, 1.34, 0.182, 0.15, 0.27, 0.03)
    block(g, number === 3 ? teal : orange, 0, 1.28, 0.206, 0.045, 0.39, 0.023)
    board = add(g, new T.Group(), -0.19, 1.15, 0.468)
    board.visible = clipboard
    block(board, '#d4af6f', 0, 0, 0, 0.48, 0.034, 0.32)
    block(board, '#fbf7ee', 0, 0.021, 0, 0.43, 0.012, 0.29)
    for (const z of [-0.08, 0, 0.08]) block(board, '#1f3441', 0, 0.032, z, 0.26, 0.008, 0.01)
  } else {
    block(g, cloth, 0, 1.45, 0, 0.4, 0.087, 0.28)
    const badge = texture(128, 64, (c) => {
      c.fillStyle = '#111a26'
      c.font = '800 60px barlow-condensed'
      c.textAlign = 'center'
      c.fillText(18 + number * 7, 64, 55)
    })
    face(g, badge, 0, 1.29, -0.209, 0.39, 0.194, pi)
    block(g, '#242832', 0, 1.26, 0.204, 0.045, 0.22, 0.019)
  }
  let phase = 0
  return (x, z, lookX, lookZ, t, raise, signal, dt, walk = false, coachId = '') => {
    if (coach) {
      const k = Object.keys(catalog.coaches).indexOf(coachId)
      cap.material = mat(['#b7aea1', '#221816', '#3d251f', '#332425', '#1c1716'][k])
      cap.scale.y = [0.076, 0.118, 0.145, 0.044, 0.106][k]
      glasses.visible = k === 4 || k === 1
      beard.visible = k === 0 || k === 2
    }
    const dx = x - g.position.x,
      dz = z - g.position.z,
      spanLength = Math.hypot(dx, dz)
    const travel = walk ? Math.min(spanLength, dt * 6.6) : spanLength
    if (spanLength > 0.001) {
      g.position.x += (dx * travel) / spanLength
      g.position.z += (dz * travel) / spanLength
    }
    const running = walk ? Math.min(1, travel / Math.max(dt * 4, 0.001)) : 0
    phase += travel * 2.36
    g.rotation.y = Math.atan2(lookX - g.position.x, lookZ - g.position.z)
    for (let i = 0; i < 2; i++) {
      const s = i ? 1 : -1,
        leg = legs[i],
        arm = arms[i]
      const stride = Math.sin(phase) * s * running
      leg.shoe.position.z = 0.067 + 0.37 * stride
      leg.shoe.position.y = 0.085 + Math.max(0, s * Math.cos(phase)) * running * 0.18
      const knee = new V(0.15 * s, 0.505, 0.087 + 0.21 * stride)
      span(leg.thigh, new V(0.134 * s, 0.945, 0), knee, 0.128)
      span(leg.shin, knee, leg.shoe.position, 0.103)
      const shoulder = new V(0.26 * s, 1.38, 0)
      const hand = new V(0.32 * s, 0.875, 0.1 - 0.2 * stride)
      if (coach) {
        if (!i) hand.set(-0.35, 1.117, 0.409)
        else
          hand.set(
            0.35 - 0.39 * raise,
            1.06 + 0.31 * raise + 0.08 * Math.sin(t * 6),
            0.42 + 0.1 * Math.cos(t * 5),
          )
      } else {
        hand.lerp(new V(0.126 * s, 2.08, 0.355), raise)
        if (i) hand.lerp(new V(0.33, 2.1, 0.05), signal)
      }
      const elbow = shoulder.clone().lerp(hand, 0.5)
      elbow.x += s * 0.085
      elbow.z -= 0.109
      elbow.y -= 0.1
      arm.hand.position.copy(hand)
      span(arm.upper, shoulder, elbow, 0.092)
      span(arm.lower, elbow, hand, 0.071)
    }
  }
}
function staff(root) {
  const crew = [0, 1, 2].map((i) => official(root, i))
  const managers = [3, 4].map((i) => official(root, i, true))
  block(root, '#2d2d2f', 0, 0.48, -9.9, 5.4, 0.96, 1.1)
  face(
    root,
    texture(768, 112, (c) => {
      c.fillStyle = '#1f1f21'
      c.fillRect(0, 0, 768, 112)
      c.textAlign = 'center'
      c.fillStyle = '#d0d0d2'
      c.font = 'italic 800 72px barlow-condensed'
      c.fillText('PLAYBOOK     /     LIVE', 384, 82)
    }),
    0,
    0.53,
    -9.33,
    5.2,
    0.76,
  )
  for (const s of [-1, 1]) {
    for (let i = 0; i < 5; i++) {
      const x = s * (6.25 + i * 0.87)
      block(root, '#343436', x, 0.459, -9.83, 0.744, 0.126, 0.68)
      block(root, '#2b2b2d', x, 0.872, -10.12, 0.744, 0.758, 0.114)
      block(root, '#838386', x, 1.19, -10.05, 0.73, 0.068, 0.03)
      for (const k of [-1, 1]) block(root, '#78828b', x + k * 0.3, 0.231, -9.84, 0.048, 0.48, 0.51)
    }
    block(root, '#cb4224', s * 11, 0.4, -9.77, 0.9, 0.8, 0.72)
    block(root, '#edece3', s * 11, 0.825, -9.77, 0.95, 0.096, 0.76)
  }
  let t = 0,
    last
  const positions = new Map()
  return (g, dt, rigs) => {
    if (!g.paused) t += dt
    const initial = last !== g
    last = g
    if (initial) positions.clear()
    const waiting = new Set(g.pendingSubs.values())
    function place(p) {
      const prev = positions.get(p.look)
      const reporting = waiting.has(g.players[p.i])
      if (reporting) {
        const slot = g.reserves[0].indexOf(g.players[p.i])
        p = { ...p, seat: 0, x: -0.85 - slot * 0.82, z: -8.38, angle: 0 }
      }
      if (prev && (prev.i !== p.i || prev.reporting !== reporting || prev.moving)) {
        const dx = p.x - prev.x,
          dz = p.z - prev.z,
          d = Math.hypot(dx, dz)
        const distance = Math.min(d, dt * (g.subWait > 0 ? 10 : 6))
        if (distance < d) {
          const step = prev.step + distance * 2.3
          p = {
            ...p,
            x: prev.x + (dx * distance) / d,
            z: prev.z + (dz * distance) / d,
            seat: 0,
            vx: 5,
            vz: 0,
            jump: 0,
            raise: 0,
            angle: Math.atan2(dx, dz),
            step,
          }
        }
        prev.moving = distance < d
      }
      positions.set(p.look, { x: p.x, z: p.z, i: p.i, step: p.step, reporting, moving: prev?.moving })
      rigs[p.look](p, g)
    }
    const b = g.ball,
      d = g.dir,
      h = smooth(g.huddle)
    const toss = g.stage === 'tip' || g.stage === 'setup'
    const half = clamp(d * b.x, -11, 10)
    const lead = clamp(half + 9, 4.8, 14.72) * d
    const trail = clamp(half - 5, -13, 4) * d
    const slot = clamp(half - 1, -10, 8.55) * d
    const sign = g.foulSignal > 0 || g.stage === 'timeout' ? 1 : 0
    const raise = g.stage === 'tip' ? smooth(g.age / 0.31) * smooth((1.03 - g.age) / 0.43) : 0
    // The baseline official becomes the trail on a change of direction.
    for (let i = 0; i < 3; i++) {
      const isLead = i === (d > 0 ? 1 : 2)
      let x = i === 0 ? slot : isLead ? lead : trail,
        z = i === 0 ? -7.86 : isLead ? 3.1 : 7.91
      if (toss) {
        x = [0, 5, -3.9][i]
        z = [-1.07, 7.78, -7.96][i]
      }
      if (h) {
        x = blend(x, (i - 1) * 1.3, h)
        z = blend(z, 0, h)
      }
      crew[i](x, z, b.x, b.z, t, i === 0 ? raise : 0, isLead ? sign : 0, dt, !initial)
    }
    for (let team = 0; team < 2; team++) {
      const s = team ? 1 : -1
      managers[team](
        s * (5.05 + 0.55 * Math.sin(t * 0.72) * (1 - h) + 2.8 * h),
        -8.59,
        b.x * (1 - h) + s * 7.85 * h,
        blend(b.z, -6, h),
        t,
        h,
        0,
        dt,
        !initial,
        team ? g.rival : g.coach,
      )
      for (let i = 0; i < g.reserves[team].length; i++) {
        const p = g.reserves[team][i],
          sit = 1 - smooth(g.huddle * 3)
        place({
          ...p,
          x: s * (6.25 + i * 0.87),
          z: -9.83 + 0.42 * (1 - sit),
          seat: sit,
          angle: Math.atan2(s * (1.6 - i * 0.87), 2.7),
          vx: 0,
          vz: 0,
          raise: 0,
          reach: 0,
          jump: 0,
        })
      }
    }
    const used = new Set(g.players.map((p) => p.look))
    for (let i = 0; i < rigs.length; i++) if (!used.has(i)) rigs[i](null, g)
    for (const p of g.ten) {
      if (!g.huddle) {
        place(p)
        continue
      }
      const s = p.team ? 1 : -1,
        k = p.i % 5,
        a = (k - 2) * 0.67
      const x = s * 7.85 + 1.92 * Math.sin(a),
        z = -8.49 + 1.77 * Math.cos(a)
      const dx = x - p.x,
        dz = z - p.z
      const u = smooth((g.huddle - k * 0.014) / 0.944)
      const face = Math.atan2(-Math.sin(a), -Math.cos(a))
      const walk = Math.atan2(dx, dz) + (g.returning ? pi : 0)
      const end = walk + Math.atan2(Math.sin(face - walk), Math.cos(face - walk)) * smooth((u - 0.79) / 0.21)
      const step = u * Math.hypot(dx, dz)
      const speed = Math.sin(pi * u) * 4.2
      place({
        ...p,
        x: p.x + dx * u,
        z: p.z + dz * u,
        angle: p.angle + Math.atan2(Math.sin(end - p.angle), Math.cos(end - p.angle)) * smooth(u * 8),
        vx: speed,
        vz: 0,
        step: p.step + step * 2.45,
        jump: p.jump * (1 - u),
        raise: p.raise * (1 - u),
        reach: 0,
      })
    }
  }
}

// Practice uses the arena's player rigs, hardwood, hoop, net and ball.
function practicePose(view, time) {
  const index = Math.min(4, Math.floor(time / 2.1))
  const t = Math.min(2.1, time - 2.1 * index)
  const hit = view.shots[index]
  const gather = smooth((t - 0.17) / 0.35)
  const raise = gather * (1 - smooth((t - 0.72) / 0.35))
  const jump = 0.27 * Math.sin(pi * clamp((t - 0.24) / 0.63, 0, 1))
  const p = {
    ...view.player,
    i: 0,
    team: 0,
    x: 7.2,
    z: 0,
    vx: 0,
    vz: 0,
    step: 0,
    angle: pi / 2,
    raise,
    jump,
    reach: 0,
  }
  const release = (p.height / 2.03) * (2.19 + 0.264) + 0.09
  const b = {
    x: p.x + 0.36,
    z: -0.37 * (1 - gather),
    y: blend(1.06 - 0.89 * Math.sin(pi * clamp(t / 0.24, 0, 1)), release, gather),
  }
  if (t >= 0.52) {
    const u = clamp((t - 0.52) / 0.85, 0, 1)
    b.x = blend(p.x + 0.36, hit ? 12.65 : 12.41, u)
    b.y = blend(release, 3.05, u) + 4 * 1.31 * u * (1 - u)
    if (t > 1.37) {
      const v = (t - 1.37) / 0.73
      const bounce = hit ? 0.52 : 0.66
      b.x = blend(b.x, p.x + 0.36, hit ? clamp((v - 0.19) / 0.81, 0, 1) : v)
      b.z = -0.37 * v
      b.y =
        v < bounce
          ? blend(3.05, 0.15, v / bounce) + (hit ? 0.23 : 1.17) * Math.sin((pi * v) / bounce)
          : blend(0.15, 1.06, (v - bounce) / (1 - bounce)) +
            0.41 * Math.sin((pi * (v - bounce)) / (1 - bounce))
    }
  }
  return {
    player: p,
    holder: t < 0.52 ? p : null,
    side: 0,
    stage: t > 0.1 && t < 0.26 ? 'load' : 'shot',
    time,
    ball: b,
    opponent: '',
    flash: hit && t >= 1.37 ? Math.max(0, 1.87 - t) : 0,
  }
}

export function basketball(world) {
  const ball = add(world, new T.Group())
  oval(ball, '#ff6611', 0, 0, 0, 0.139, 0.139, 0.139).castShadow = true
  for (let i = 0; i < 3; i++) ring(ball, '#271419', 0, 0, 0, 0.139, 0.006, 0).rotation.y = (pi * i) / 3
  ring(ball, '#341d13', 0, 0, 0, 0.14, 0.006)
  return ball
}
export function createScene(canvas) {
  const renderer = new T.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' })
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFSoftShadowMap
  const world = new T.Scene()
  world.background = new T.Color('#161619')
  world.fog = new T.FogExp2('#252528', 0.009)
  const camera = new T.PerspectiveCamera(38, 1, 0.3, 105)
  const key = add(world, new T.DirectionalLight('#ffe7cc', 2.32), -4, 17, 7)
  key.castShadow = true
  Object.assign(key.shadow.camera, { left: -17, right: 17, bottom: -13, top: 13, near: 0.1, far: 42 })
  key.shadow.mapSize.set(2048, 2048)
  key.shadow.bias = -0.00045
  key.shadow.normalBias = 0.015
  key.shadow.radius = 3
  world.add(new T.HemisphereLight('#fffaff', '#d9ac97', 1.51))
  add(world, new T.DirectionalLight('#e2e4e8', 1.64), 7, 6, -12)
  const portraitLight = add(world, new T.DirectionalLight('#ffeed8', 1.48), 2, 3, 6)
  const paintCourt = arena(world)
  const nets = [hoop(world, 1), hoop(world, -1)]
  const staffGroup = add(world, new T.Group())
  const sideline = staff(staffGroup)
  const busts = []
  const rigs = Array.from({ length: 23 }, (_, i) =>
    player(world, i, (i >= 15 && i < 20) || (i >= 5 && i < 10), busts),
  )
  setPhotographer(portraits(renderer, busts))
  const ball = basketball(world)
  const shadow = face(world, shadowMap, 0, 0.017, 0, 0.57, 0.4)
  shadow.rotation.x = -pi / 2
  const focus = ring(world, teal, 0, 0.027, 0, 0.57, 0.024)
  focus.material = mat(teal, false)
  let x = 0,
    z = 0,
    zoom = 0
  function resize() {
    const w = canvas.clientWidth,
      h = canvas.clientHeight
    renderer.setPixelRatio(Math.min(devicePixelRatio, 1.75))
    renderer.setSize(w, h, false)
    camera.aspect = w / h
    camera.updateProjectionMatrix()
  }
  addEventListener('resize', resize)
  resize()
  return (g, dt, view = null) => {
    paintCourt(g?.kits[0] || view?.kit)
    portraitLight.visible = !!view?.pair
    staffGroup.visible = !view
    if (view) {
      x = z = zoom = 0
      const time = view.time
      for (const rig of rigs) rig(null)
      focus.visible = false
      ball.visible = shadow.visible = !!view.player
      if (view.pair) {
        const depth = 6.55
        const dx = depth * Math.tan((19 * pi) / 180) * camera.aspect * 0.39
        const u = smooth(time / 0.65)
        view.pair.forEach((p, i) => {
          const s = i ? 1 : -1
          const pose = {
            ...p,
            x: s * dx,
            z: -(1 - u) * 1.25,
            angle: -0.16 * s,
            team: 0,
            i,
            step: u * 3.25,
            raise: 0,
            reach: 0,
            jump: 0,
            vx: 0,
            vz: 3.1 * Math.sin(pi * u),
          }
          rigs[p.look](pose, { time, side: 0, kits: [view.kit] })
        })
        camera.position.set(0, 1.23, depth)
        camera.lookAt(0, 0.62, 0)
      } else if (view.player) {
        const pose = practicePose(view, time)
        const b = pose.ball
        rigs[pose.player.look](pose.player, { ...pose, kits: [view.kit] })
        ball.position.set(b.x, b.y, b.z)
        ball.scale.setScalar(1.07)
        ball.rotation.set(0, 0, time * 10)
        shadow.position.set(b.x, 0.016, b.z)
        shadow.material.opacity = clamp(1 - b.y * 0.15, 0.22, 1)
        nets[0].scale.y = 1 + pose.flash * Math.sin(pose.flash * 24) * 0.48
        camera.position.set(
          5.6 + 0.34 * Math.sin(time * 0.47),
          2.24,
          7.45 + Math.max(0, 1.6 - camera.aspect) * 3.4,
        )
        camera.lookAt(9.36, 2.03, 0)
      } else {
        camera.position.set(9.77 + Math.sin(time * 0.28) * 0.26, 1.98, 2.04)
        camera.lookAt(11.75, 3.03, -0.88)
        nets[0].scale.y = 1
      }
      renderer.render(world, camera)
      return
    }
    const b = g.ball
    const tip = g.stage === 'tip'
    const h = smooth(g.huddle),
      close = smooth((g.huddle - 0.38) / 0.62)
    const target = g.stop === 'Start Game' ? 0 : clamp(b.x * 0.66, -8, 8)
    x += (target - x) * (1 - Math.exp(-dt * 3.8))
    z += (b.z * 0.25 - z) * (1 - Math.exp(-dt * 3))
    const desired = g.stop === 'Start Game' ? 0 : tip ? 1.85 : 1
    zoom += (desired - zoom) * (1 - Math.exp(-dt * 2.4))
    const distance = 1.15 - 0.17 * zoom + Math.max(0, 1.58 - camera.aspect) * 0.52
    camera.position.set(
      blend(x * 0.6 * (1 - h), -6.25, close),
      blend(16.1 * distance, 5.5, close),
      blend(20.25 * distance + z, 0.1, close),
    )
    camera.lookAt(
      blend(x * (1 - h), -7.85, close),
      blend(1.04 + g.flash * 0.125, 0.72, close),
      blend(z + 3.42 * distance, -7.44, h * 0.24 + close * 0.76),
    )
    if (g.dunk?.t) {
      const { t, rim } = g.dunk
      const push = smooth(t / 0.68) * (1 - smooth((t - 0.74) / 0.6))
      const aim = new V(blend(x * (1 - h), -7.85, close), 1.04 + g.flash * 0.125, z + 3.42 * distance)
      camera.position.lerp(new V(rim * 0.57, 6.05, 10.5), push * 0.78)
      aim.lerp(new V(rim * 0.905, 1.62, 0.45), push * 0.94)
      camera.lookAt(aim)
    }
    camera.updateMatrixWorld()
    sideline(g, dt, rigs)
    ball.visible = shadow.visible = h < 0.035
    ball.position.set(b.x, b.y, b.z)
    ball.scale.setScalar(1.14)
    ball.rotation.set(g.time * 8, g.time * 5, g.time * 12)
    shadow.position.set(b.x, 0.016, b.z)
    shadow.material.opacity = clamp(1 - b.y * 0.14, 0.27, 1)
    focus.visible = !!g.holder && !g.huddle && !g.dunk
    if (g.holder) {
      focus.position.set(g.holder.x, 0.031, g.holder.z)
      focus.material = mat(g.kits[g.holder.team].hex, false)
    }
    for (const [i, net] of nets.entries()) {
      const t = (g.q >= 3 ? 1 - g.scoringSide : g.scoringSide) === i ? g.flash : 0
      const slam = g.dunk?.rim === net.parent.position.x && g.made ? Math.max(0, (g.dunk.t || 0) - 0.72) : 0
      const recoil = slam ? Math.sin(slam * 39) * Math.exp(-slam * 8) : 0
      net.parent.position.y = -recoil * 0.126
      net.scale.y = 1 + t * Math.sin(t * 23) * 0.31 + recoil * 0.55
      net.rotation.z = Math.sin(t * 32) * 0.22 * t
    }
    renderer.render(world, camera)
  }
}
