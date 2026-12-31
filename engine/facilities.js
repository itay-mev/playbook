import * as T from 'three'
import { add, block, mat, shape, texture } from './geometry.js'

const steel = '#293342', rubber = '#1c2027', chrome = '#aeb8bf', wood = '#a46f48'
const light = () => mat('#fff6dc', false)
const sides = [-1, 1]
const disc = new T.CylinderGeometry(1, 1, 1, 24)
function cylinder(root, color, x, y, z, radius, length) {
  const mesh = shape(root, disc, color, x, y, z, radius, length, radius)
  mesh.rotation.z = Math.PI / 2
  return mesh
}

// The room is static. Batch repeated bolts, weights, slats and window frames together.
function batch(root) {
  const sets = new Map()
  root.updateMatrixWorld(true)
  root.traverse((mesh) => {
    if (!mesh.isMesh || mesh.material.map) return
    const key = mesh.geometry.id + '/' + mesh.material.id
    if (!sets.has(key)) sets.set(key, [])
    sets.get(key).push(mesh)
  })
  for (const meshes of sets.values()) {
    if (meshes.length < 2) continue
    const { geometry, material } = meshes[0]
    const group = add(root, new T.InstancedMesh(geometry, material, meshes.length))
    meshes.forEach((mesh, index) => {
      group.setMatrixAt(index, mesh.matrixWorld)
      mesh.removeFromParent()
    })
  }
}

function crest(root, x, y, z, size) {
  const map = texture(384, 384, (c) => c.scale(384 / 42, 384 / 42))
  shape(root, new T.PlaneGeometry(size, size),
    new T.MeshBasicMaterial({ map, transparent: true }), x, y, z)
  let current
  return (kit) => {
    if (current?.logo === kit.logo && current?.hex === kit.hex) return
    const c = map.image.getContext('2d')
    c.clearRect(0, 0, 42, 42)
    c.fillStyle = kit.hex
    c.strokeStyle = kit.ink
    c.lineWidth = 0.85
    const path = new Path2D(kit.path)
    c.stroke(path)
    c.fill(path, 'evenodd')
    map.needsUpdate = true
    current = kit
  }
}

function liftingStation(room, x) {
  const rack = add(room, new T.Group(), x, 0, -4.58)
  const red = '#ae4533'
  for (const s of sides) {
    const edge = s * 0.64
    block(rack, steel, edge, 0.065, 0, 0.135, 0.13, 1.68)
    for (const z of [-0.59, 0.34]) {
      block(rack, steel, edge, 1.28, z, 0.11, 2.56, 0.11)
      block(rack, red, edge, 0.24, z, 0.135, 0.42, 0.137)
    }
    block(rack, steel, edge, 2.5, -0.12, 0.12, 0.12, 1.12)
    block(rack, red, edge, 1.49, 0.45, 0.12, 0.11, 0.22)
    for (let y = 0.54; y < 2.42; y += 0.116)
      block(rack, '#11141a', edge, y, 0.4, 0.033, 0.038, 0.012)
    for (const [y, color] of [[0.4, '#315880'], [0.99, '#bc873a']]) {
      cylinder(rack, chrome, s * 0.85, y, -0.6, 0.026, 0.53)
      for (const offset of [0.76, 0.86, 0.96])
        cylinder(rack, color, s * offset, y, -0.6, 0.235, 0.085)
    }
    for (const offset of [0.81, 0.915, 1.02])
      cylinder(rack, offset === 1.02 ? red : rubber, offset * s, 1.585, 0.46, 0.24, 0.098)
    cylinder(rack, rubber, 1.07 * s, 1.585, 0.46, 0.155, 0.02)
  }
  cylinder(rack, chrome, 0, 1.585, 0.46, 0.033, 2.38)
  block(rack, red, 0, 2.46, -0.59, 1.39, 0.17, 0.11)
  cylinder(rack, rubber, 0, 2.4, 0.34, 0.037, 1.35)
  for (const z of [0.15, 1.21]) {
    block(rack, steel, 0, 0.215, z, 0.08, 0.42, 0.085)
    block(rack, rubber, 0, 0.05, z, 0.6, 0.085, 0.13)
  }
  block(rack, rubber, 0, 0.476, 0.68, 0.39, 0.145, 1.57)
}

function dumbbells(room, x) {
  const rack = add(room, new T.Group(), x, 0, -4.86)
  for (const s of sides) {
    block(rack, steel, s * 1.09, 0.57, 0, 0.09, 1.13, 0.105).rotation.x = -0.25
    block(rack, rubber, s * 1.09, 0.05, 0, 0.15, 0.1, 0.76)
  }
  for (let row = 0; row < 3; row++) {
    const y = 0.34 + row * 0.344, z = 0.17 - row * 0.17
    block(rack, '#414f58', 0, y - 0.134, z, 2.35, 0.08, 0.35)
    for (const dx of [-0.807, -0.269, 0.269, 0.807]) {
      cylinder(rack, chrome, dx, y, z, 0.027, 0.42)
      for (const s of sides) {
        cylinder(rack, rubber, dx + s * 0.155, y, z, 0.125, 0.149)
        cylinder(rack, '#686f72', dx + s * 0.161, y, z, 0.128, 0.014)
      }
    }
  }
}

function weightRoom(room) {
  const tiles = texture(512, 512, (c, w, h) => {
    c.fillStyle = '#343b44'
    c.fillRect(0, 0, w, h)
    let state = 19
    const noise = () => (state = (Math.imul(state, 1664525) + 1013904223) >>> 0) / 4294967296
    for (let i = 0; i < 6600; i++) {
      c.fillStyle = i % 2 ? '#11162140' : '#a2a7a926'
      c.fillRect(noise() * w, noise() * h, 1.6, 1.8)
    }
    c.strokeStyle = '#15191f99'
    c.lineWidth = 3
    c.strokeRect(0, 0, w, h)
  })
  tiles.wrapS = tiles.wrapT = T.RepeatWrapping
  tiles.repeat.set(22, 14)
  const floor = shape(room, new T.PlaneGeometry(22, 14), new T.MeshStandardMaterial({ map: tiles }), 0, 0, 1)
  floor.rotation.x = -Math.PI / 2
  floor.receiveShadow = true
  for (const z of [-2.76, 2.58])
    block(room, '#d19a52', 0, 0.001, z, 22, 0.002, 0.054)
  block(room, '#464e56', 0, 3, -5.93, 22, 6, 0.22)
  block(room, '#222831', 0, 0.83, -5.78, 22, 1.66, 0.12)
  for (let i = -6; i <= 6; i++) {
    block(room, '#2c333b', i * 1.6, 2.8, -5.79, 0.037, 5.6, 0.054)
    block(room, '#1b222b', i * 1.6, 3.45, -5.66, 1.61, 0.23, 0.27)
    block(room, light(), i * 1.6, 3.415, -5.51, 1.54, 0.043, 0.038)
  }
  for (const s of sides) {
    block(room, '#bf713c', s * 6.8, 1.69, -5.69, 9.5, 0.089, 0.03)
    for (const x of [3.67, 6.87]) liftingStation(room, x * s)
    dumbbells(room, 1.207 * s)
    dumbbells(room, 9.27 * s)
  }
  for (let i = -16; i <= 16; i++)
    block(room, wood, i * 0.148, 2.1, -5.66, 0.115, 4.2, 0.09)
  cylinderBadge(room, 0, 2.267, -5.55, 0.93)
  return crest(room, 0, 2.267, -5.451, 1.4)
}

function cylinderBadge(room, x, y, z, radius) {
  for (const [offset, scale, color] of [[0, 1, '#c8bba6'], [0.04, 0.95, rubber]]) {
    const plaque = shape(room, disc, color, x, y, z + offset, radius * scale, 0.09, radius * scale)
    plaque.rotation.x = Math.PI / 2
  }
}

// Tall clerestory windows keep the ball readable against the sky at the top of its arc.
function windows(root, width) {
  const sky = texture(1024, 256, (c, w, h) => {
    const gradient = c.createLinearGradient(0, 0, 0, h)
    gradient.addColorStop(0, '#84acc7')
    gradient.addColorStop(0.72, '#dae6e9')
    gradient.addColorStop(1, '#fff4d1')
    c.fillStyle = gradient
    c.fillRect(0, 0, w, h)
    for (let i = 0; i < 44; i++) {
      c.fillStyle = i % 2 ? '#97b5c0' : '#aac1c6'
      c.fillRect(i * 24, 204 + Math.sin(i * 2.71) * 34, 32, 100)
    }
    c.fillStyle = '#ffffff21'
    c.transform(1, 0, -0.62, 1, 0, 0)
    for (let x = 0; x < 1300; x += 252) c.fillRect(x, 0, 79, h)
  })
  sky.wrapS = T.RepeatWrapping
  sky.repeat.x = width / 13
  shape(root, new T.PlaneGeometry(width, 3.1), new T.MeshBasicMaterial({ map: sky }), 0, 5.67, 0.19)
  for (let x = -width / 2; x < width / 2; x += 1.5)
    block(root, steel, x, 5.67, 0.23, 0.055, 3.12, 0.09)
  for (const y of [4.12, 5.21, 7.22])
    block(root, steel, 0, y, 0.27, width, 0.074, 0.13)
}
function gymWall(wall, width) {
  block(wall, '#c6c6bd', 0, 4.7, 0, width, 9.4, 0.25)
  block(wall, '#162531', 0, 1.05, 0.14, width, 2.1, 0.09)
  for (let x = 0.5; x < width; x++)
    block(wall, '#33475b', x - width / 2, 1.06, 0.236, 0.98, 2.03, 0.1)
  for (let y = 2.2; y < 3.98; y += 0.147)
    block(wall, wood, 0, y, 0.164, width, 0.137, 0.076)
  block(wall, steel, 0, 4.045, 0.23, width, 0.142, 0.32)
  windows(wall, width)
  for (let x = -width / 2; x <= width / 2; x += 6) {
    block(wall, '#606a72', x, 5.145, 0.39, 0.2, 8.43, 0.28)
    block(wall, '#293a4e', x, 1.09, 0.415, 0.27, 2.17, 0.36)
    block(wall, '#d48642', x, 2.063, 0.414, 0.284, 0.054, 0.377)
  }
}
function ballCart(room, x, basketball) {
  const cart = add(room, new T.Group(), x, 0, -8.33)
  cart.rotation.y = -0.35
  const sample = basketball(new T.Group())
  for (const s of sides) {
    block(cart, chrome, s * 0.908, 0.68, 0, 0.05, 1.19, 0.049)
    block(cart, steel, s * 0.908, 0.137, 0, 0.081, 0.082, 0.63)
    for (const z of [-0.254, 0.254]) cylinder(cart, rubber, s * 0.908, 0.062, z, 0.063, 0.052)
  }
  for (const y of [0.36, 0.71, 1.06]) {
    for (const z of [-0.091, 0.091]) cylinder(cart, chrome, 0, y - 0.11, z, 0.018, 1.86)
    for (let i = 0; i < 6; i++) {
      const ball = add(cart, sample.clone(), (i - 2.5) * 0.299, y, 0)
      ball.rotation.set(y, i, 0.5 * i)
    }
  }
}
function trainingCourt(room, basketball) {
  gymWall(add(room, new T.Group(), 0, 0, -9.68), 36)
  const end = add(room, new T.Group(), 17.54, 0, 0)
  end.rotation.y = -Math.PI / 2
  gymWall(end, 20)
  block(room, '#64707a', 0, 9.16, 0, 36, 0.3, 20)
  for (let x = -15; x < 18; x += 3) {
    block(room, steel, x, 8.51, 0, 0.17, 0.53, 20)
    block(room, light(), x, 8.23, 0, 0.124, 0.054, 16)
  }
  for (const x of [3.4, 10.97, 14.9]) {
    block(room, wood, x, 0.46, -8.62, 2.92, 0.093, 0.5)
    for (const s of sides) block(room, steel, x + s * 1.17, 0.223, -8.62, 0.124, 0.446, 0.4)
    block(room, '#c5ceca', x - 0.76, 0.527, -8.58, 0.4, 0.042, 0.52)
    block(room, '#c5ceca', x - 0.76, 0.404, -8.323, 0.4, 0.244, 0.023)
    block(room, '#5d727c', x - 0.76, 0.332, -8.31, 0.4, 0.026, 0.008)
    for (const dx of [0.71, 0.91]) {
      shape(room, disc, '#236960', x + dx, 0.646, -8.6, 0.068, 0.28, 0.068)
      shape(room, disc, '#ff953c', x + dx, 0.788, -8.6, 0.07, 0.042, 0.07)
    }
  }
  ballCart(room, 8.12, basketball)
  for (const x of [2, 3.13, 4.26, 5.39]) {
    shape(room, new T.ConeGeometry(0.154, 0.36, 12), '#f16b26', x, 0.18, -6.63)
    block(room, '#de5017', x, 0.019, -6.63, 0.333, 0.039, 0.333)
  }
  cylinderBadge(room, 9, 3.075, -9.34, 0.924)
  return crest(room, 9, 3.075, -9.24, 1.35)
}

// Allocate each space on its first visit. Reuse the court, rims and actors across drills.
export function practiceRooms(world, basketball) {
  const gym = add(world, new T.Group())
  const weights = add(world, new T.Group())
  let gymLogo, weightsLogo
  return (view) => {
    gym.visible = !!view?.player
    weights.visible = !!view?.conditioning
    if (gym.visible) {
      if (!gymLogo) {
        gymLogo = trainingCourt(gym, basketball)
        batch(gym)
      }
      gymLogo(view.kit)
    }
    if (weights.visible) {
      if (!weightsLogo) {
        weightsLogo = weightRoom(weights)
        batch(weights)
      }
      weightsLogo(view.kit)
    }
  }
}
