import * as T from 'three'
import { add, block, limb, oval, shape, span } from './geometry.js'

// Silhouette and wardrobe belong to the coach. The lapel patch follows the school.
const looks = {
  jozef_seweryn: {
    skin: '#efb285',
    hair: '#c6c0b9',
    coat: '#82273a',
    pants: '#292634',
    width: 1.16,
    height: 0.97,
    waist: 0.28,
  },
  ike_joel: {
    skin: '#82442e',
    hair: '#201921',
    coat: '#283d69',
    pants: '#3a4356',
    width: 0.94,
    height: 1.03,
    waist: 0.214,
  },
  terance_caelan: {
    skin: '#b46d42',
    hair: '#432821',
    coat: '#cc9964',
    pants: '#362f32',
    width: 1.05,
    height: 1.06,
    waist: 0.246,
  },
  harley_ramsey: {
    skin: '#773a28',
    hair: '#251c1b',
    coat: '#d23e20',
    pants: '#242331',
    width: 1.11,
    height: 0.95,
    waist: 0.25,
  },
  kyro_austin: {
    skin: '#dd9f71',
    hair: '#1d202a',
    coat: '#f0e9d8',
    pants: '#24334a',
    width: 0.99,
    height: 1,
    waist: 0.225,
  },
}
// Visiting staff use plain quarter-zips with a small school patch.
for (const [i, [width, height, waist, cut, skin, hair, coat]] of [
  [1.13, 1.02, .27, 'bald', '#995235', '#372a24', '#4c5664'],
  [.96, 1.09, .22, 'bun', '#ce8658', '#38231d', '#344456'],
  [1.06, .96, .25, 'cap', '#e8a775', '#63422f', '#655e54'],
  [1, 1.01, .23, 'round', '#74462e', '#2b201e', '#495a57'],
  [1.19, .94, .3, 'beard', '#e5a575', '#704432', '#414d5d'],
  [.91, 1.06, .21, 'crest', '#b06b40', '#2c2221', '#616774'],
  [1.08, 1.08, .26, 'flat', '#87492e', '#24201f', '#384256'],
  [.99, .95, .24, 'waves', '#ecb58c', '#938376', '#4d545c'],
  [1.14, 1.03, .28, 'visor', '#c68152', '#49352a', '#484856'],
  [.94, .99, .22, 'long', '#b87249', '#342723', '#3c505b'],
].entries()) {
  looks['visitor_' + i] = { width, height, waist, cut, skin, hair, coat, pants: '#272b33' }
}
function visitorHair(head, { hair, cut, coat }) {
  if (cut === 'bald') return
  if (cut === 'beard') oval(head, hair, 0, -.15, .059, .155, .122, .145)
  if (cut === 'cap' || cut === 'visor') {
    oval(head, coat, 0, .12, .153, .184, .017, .162)
    oval(head, coat, 0, .13, 0, .19, .038, .19)
    if (cut === 'cap') return oval(head, coat, 0, .15, -.018, .185, .114, .186)
  }
  oval(head, hair, 0, .135, -.032, .186, .119, .187)
  if (cut === 'bun') oval(head, hair, 0, .247, -.14, .101, .11, .11)
  if (cut === 'round') oval(head, hair, 0, .16, -.048, .236, .193, .238)
  if (cut === 'crest') oval(head, hair, 0, .204, 0, .07, .12, .179)
  if (cut === 'flat') block(head, hair, 0, .21, -.013, .329, .149, .309)
  if (cut === 'long') oval(head, hair, 0, -.054, -.133, .199, .32, .125)
  if (cut === 'waves') for (const s of [-1, 0, 1])
    oval(head, hair, .115 * s, .196 - s * .02, .054, .092, .081, .11)
}
const V = T.Vector3
const dark = '#211b20',
  white = '#fff5df'
function glasses(head, round) {
  const frame = round ? '#ebb966' : '#181922'
  for (const s of [-1, 1]) {
    const x = s * 0.078
    if (round) shape(head, new T.TorusGeometry(0.064, 0.009, 6, 16), frame, x, 0.005, 0.186)
    else {
      for (const k of [-1, 1]) {
        block(head, frame, x, 0.006 + k * 0.046, 0.184, 0.134, 0.017, 0.017)
        block(head, frame, x + k * 0.061, 0.006, 0.184, 0.015, 0.102, 0.017)
      }
    }
    block(head, frame, s * 0.154, 0.023, 0.085, 0.014, 0.016, 0.196).rotation.y = -s * 0.12
  }
  block(head, frame, 0, 0.017, 0.19, 0.044, 0.012, 0.014)
}

function face(head, id, look) {
  const { skin, hair } = look
  oval(head, skin, 0, 0, 0, 0.17, 0.222, 0.177)
  for (const s of [-1, 1]) {
    oval(head, skin, s * 0.166, -0.016, 0, 0.032, 0.052, 0.036)
    oval(head, dark, s * 0.072, 0.003, 0.162, 0.017, 0.02, 0.015)
    block(
      head,
      id === 'jozef_seweryn' ? '#736464' : hair,
      s * 0.072,
      0.058,
      0.157,
      0.082,
      0.021,
      0.016,
    ).rotation.z = s * 0.15
  }
  oval(head, skin, 0, -0.041, 0.169, 0.031, 0.039, 0.033)
  if (look.cut) return visitorHair(head, look)
  if (id === 'jozef_seweryn' || id === 'terance_caelan') {
    oval(head, hair, 0, -0.136, 0.039, 0.154, 0.123, 0.143)
    for (const s of [-1, 1]) {
      oval(head, hair, s * 0.05, -0.09, 0.161, 0.069, 0.033, 0.04).rotation.z = -s * 0.28
      oval(head, hair, s * 0.138, -0.067, 0.06, 0.029, 0.081, 0.056)
    }
  }
  if (id === 'jozef_seweryn') {
    for (const s of [-1, 1]) oval(head, hair, s * 0.132, 0.094, -0.024, 0.062, 0.116, 0.151)
    oval(head, hair, 0, 0.174, -0.02, 0.18, 0.091, 0.178)
    oval(head, '#e4dbd3', -0.044, 0.182, 0.054, 0.143, 0.077, 0.118).rotation.z = 0.25
  } else if (id === 'ike_joel') {
    oval(head, hair, 0, 0.127, -0.023, 0.176, 0.095, 0.176)
    shape(head, new T.CylinderGeometry(0.166, 0.164, 0.128, 12), hair, 0, 0.21, -0.022)
    oval(head, hair, 0, 0.269, -0.022, 0.165, 0.026, 0.165)
    oval(head, hair, 0, -0.176, 0.102, 0.067, 0.056, 0.049)
    glasses(head, true)
  } else if (id === 'terance_caelan') {
    oval(head, hair, 0, 0.168, -0.036, 0.197, 0.131, 0.198)
    for (let i = 0; i < 11; i++) {
      const a = (i * 2 * Math.PI) / 11
      oval(
        head,
        hair,
        Math.sin(a) * 0.16,
        0.143 + Math.cos(a) * 0.034 + 0.018 * Math.sin(4 * a),
        Math.cos(a) * 0.155 - 0.028,
        0.077,
        0.083,
        0.087,
      )
    }
  } else if (id === 'harley_ramsey') {
    for (const s of [-1, 1]) {
      oval(head, '#777178', s * 0.149, 0.056, -0.069, 0.029, 0.078, 0.084)
      oval(head, hair, s * 0.043, -0.088, 0.153, 0.06, 0.022, 0.034).rotation.z = -s * 0.2
    }
  } else {
    oval(head, hair, 0, 0.122, -0.04, 0.178, 0.139, 0.18)
    oval(head, hair, 0.012, 0.186, 0.049, 0.187, 0.096, 0.143).rotation.z = 0.23
    oval(head, hair, -0.065, 0.163, 0.11, 0.118, 0.056, 0.077).rotation.z = 0.31
    glasses(head, false)
  }
}

export function coachFigure(id) {
  const look = looks[id] || looks.kyro_austin
  const { skin, coat, pants, width, height, waist } = look
  const model = new T.Group()
  const track = id === 'harley_ramsey',
    rolled = id === 'kyro_austin'
  const body = add(model, new T.Group(), 0, 0.93, 0)
  const head = add(body, new T.Group(), 0, 0.75, 0.016)
  face(head, id, look)
  oval(body, skin, 0, 0.551, 0, 0.107, 0.13, 0.106)
  shape(body, new T.CylinderGeometry(0.292, waist, 0.571, 16), coat, 0, 0.26, 0, 1, 1, 0.73)
  oval(body, coat, 0, 0.508, 0, 0.293, 0.079, 0.207)
  oval(body, pants, 0, -0.013, 0, waist, 0.101, 0.174)
  const patch = new T.MeshStandardMaterial({ color: '#2acdbf' })
  block(body, patch, 0.168, 0.399, 0.165, 0.075, 0.053, 0.021).rotation.y = 0.51
  if (look.cut) {
    oval(body, coat, 0, .552, 0, .14, .056, .135)
    block(body, '#20242a', 0, .44, .208, .018, .21, .019)
    block(body, '#a9aaac', 0, .515, .222, .024, .048, .012)
  } else if (track) {
    oval(body, '#a32d1b', 0, 0.553, 0, 0.146, 0.074, 0.129)
    block(body, white, 0, 0.305, 0.205, 0.025, 0.49, 0.016)
    for (const s of [-1, 1])
      block(body, dark, s * 0.059, 0.406, 0.219, 0.015, 0.331, 0.014).rotation.z = -s * 0.36
    block(body, '#e9cfa5', 0, 0.239, 0.226, 0.058, 0.069, 0.035)
  } else {
    const shirt = id === 'ike_joel' ? '#f4b734' : id === 'terance_caelan' ? '#24202a' : white
    oval(body, shirt, 0, 0.553, 0, 0.14, 0.058, 0.134)
    block(body, shirt, 0, 0.363, 0.2, 0.147, 0.38, 0.014)
    for (const s of [-1, 1]) {
      block(body, rolled ? white : coat, s * 0.094, 0.38, 0.214, 0.061, 0.37, 0.028).rotation.z = -s * 0.285
    }
    if (rolled || id === 'jozef_seweryn') {
      block(body, rolled ? '#24334a' : '#37212b', 0, 0.326, 0.229, 0.054, 0.416, 0.022)
      block(body, '#302736', 0, 0.514, 0.235, 0.062, 0.062, 0.026).rotation.z = 0.78
    }
  }
  const board = add(body, new T.Group(), -0.18, 0.181, 0.439)
  block(board, '#805336', 0, 0, 0, 0.49, 0.035, 0.34)
  block(board, '#fbf7ee', 0, 0.021, 0, 0.45, 0.01, 0.302)
  for (const z of [-0.08, 0, 0.08]) block(board, '#1f3441', 0, 0.031, z, 0.231, 0.007, 0.011)
  const sides = [-1, 1].map((s) => {
    oval(body, coat, s * 0.248, 0.461, 0, 0.108, 0.122, 0.121)
    return {
      s,
      upper: limb(body, coat),
      forearm: limb(body, rolled ? skin : coat),
      cuff: limb(body, rolled ? '#d6d1c5' : white),
      hand: oval(body, skin, 0, 0, 0, 0.066, 0.083, 0.065),
      thigh: limb(model, pants),
      shin: limb(model, pants),
      shoe: oval(model, track ? white : '#211c22', s * 0.185, 0.083, 0, 0.103, 0.081, 0.185),
    }
  })
  model.traverse((o) => {
    if (o.isMesh) o.castShadow = true
  })
  model.scale.set(width, height, width)
  function pose(t, h, phase, run, color, showBoard = true) {
    if (color) patch.color.set(color)
    const wave = Math.sin(t * (track ? 4 : 2.6))
    body.rotation.x = (track ? 0.14 : 0.035) + h * 0.08 + run * 0.12
    head.rotation.x = 0.23 * h + wave * 0.027
    head.rotation.y = 0.15 * Math.sin(t * 1.8)
    board.visible = showBoard && h > 0.55
    board.scale.setScalar(Math.min(1, Math.max(0, (h - 0.55) / 0.24)))
    for (const { s, upper, forearm, cuff, hand, thigh, shin, shoe } of sides) {
      const stride = s * run * Math.sin(phase)
      shoe.position.z = 0.07 + s * 0.061 + stride * 0.34
      shoe.position.y = 0.083 + Math.max(0, s * Math.cos(phase)) * run * 0.18
      const knee = new V(s * 0.158, 0.497, 0.065 + stride * 0.21)
      span(thigh, new V(s * 0.128, 0.93, 0), knee, 0.133)
      span(shin, knee, shoe.position, 0.109)
      const shoulder = new V(s * 0.26, 0.45, 0)
      const palm = hand.position
      // Hips, raised play call, wide directions, urging the press, and a hand at the chin.
      if (id === 'jozef_seweryn') palm.set(s * 0.293, 0.143 + wave * 0.018, 0.11)
      else if (id === 'ike_joel' && s > 0) palm.set(0.439, 0.906 + wave * 0.121, 0.38)
      else if (id === 'terance_caelan') palm.set(s * 0.63, 0.386 + s * wave * 0.134, 0.48)
      else if (track) palm.set(s * 0.394, 0.399 + wave * 0.157, 0.53 + wave * 0.053)
      else if (rolled && s > 0) palm.set(0.08, 0.544, 0.237)
      else palm.set(0.34 * s, -0.106, 0.153 + 0.041 * wave)
      palm.lerp(new V(s * 0.34, -0.102, 0.12 - stride * 0.23), run)
      palm.lerp(
        s < 0 ? new V(-0.353, 0.118, 0.409) : new V(0.1 + wave * 0.111, 0.29 + wave * 0.078, 0.464),
        h,
      )
      const axis = palm.clone().sub(shoulder)
      const bend = new V(s * (id === 'jozef_seweryn' ? 1.4 : 0.43), -1, -0.72)
      const extension = Math.sqrt(Math.max(0.003, 0.337 ** 2 - axis.lengthSq() / 4))
      axis.normalize()
      bend.addScaledVector(axis, -axis.dot(bend)).normalize()
      const elbow = shoulder.clone().lerp(palm, 0.5).addScaledVector(bend, extension)
      span(upper, shoulder, elbow, 0.103)
      span(forearm, elbow, elbow.clone().lerp(palm, 0.875), rolled ? 0.072 : 0.084)
      span(
        cuff,
        elbow.clone().lerp(palm, rolled ? 0 : 0.78),
        elbow.clone().lerp(palm, rolled ? 0.17 : 0.91),
        rolled ? 0.096 : 0.085,
      )
    }
  }
  return { model, pose }
}
