import * as T from 'three'
const V = T.Vector3
const box = new T.BoxGeometry(),
  sphere = new T.SphereGeometry(1, 12, 9)
const mats = new Map()
export function texture(w, h, paint) {
  const canvas = document.createElement('canvas')
  canvas.width = w
  canvas.height = h
  paint(canvas.getContext('2d'), w, h)
  const map = new T.CanvasTexture(canvas)
  map.colorSpace = T.SRGBColorSpace
  map.anisotropy = 8
  return map
}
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
const limbGeo = new T.CylinderGeometry(0.8, 1, 1, 10)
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

export { add, block, box, limb, mat, oval, shape, span, sphere }
