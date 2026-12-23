// Minimal CFrame maths that mirrors Roblox conventions:
//   right-handed, Y up, "front" of a part is -Z, rotation matrix is row-major (R00..R22).

const D2R = Math.PI / 180;

export const v = {
  add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]],
  sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]],
  mul: (a, s) => [a[0] * s, a[1] * s, a[2] * s],
  dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2],
  cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
  len: (a) => Math.hypot(a[0], a[1], a[2]),
  norm: (a) => {
    const l = Math.hypot(a[0], a[1], a[2]) || 1;
    return [a[0] / l, a[1] / l, a[2] / l];
  },
  lerp: (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t],
};

const mulR = (a, b) => {
  const o = new Array(9);
  for (let i = 0; i < 3; i++)
    for (let j = 0; j < 3; j++) o[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
  return o;
};
const mulV = (r, p) => [
  r[0] * p[0] + r[1] * p[1] + r[2] * p[2],
  r[3] * p[0] + r[4] * p[1] + r[5] * p[2],
  r[6] * p[0] + r[7] * p[1] + r[8] * p[2],
];

export class CF {
  constructor(p = [0, 0, 0], r = [1, 0, 0, 0, 1, 0, 0, 0, 1]) {
    this.p = p;
    this.r = r;
  }
  static at(x = 0, y = 0, z = 0) {
    return Array.isArray(x) ? new CF([...x]) : new CF([x, y, z]);
  }
  /** CFrame.Angles(rx, ry, rz) in degrees (XYZ order, same as Roblox). */
  static rot(rx = 0, ry = 0, rz = 0) {
    const [cx, sx, cy, sy, cz, sz] = [
      Math.cos(rx * D2R), Math.sin(rx * D2R),
      Math.cos(ry * D2R), Math.sin(ry * D2R),
      Math.cos(rz * D2R), Math.sin(rz * D2R),
    ];
    const X = [1, 0, 0, 0, cx, -sx, 0, sx, cx];
    const Y = [cy, 0, sy, 0, 1, 0, -sy, 0, cy];
    const Z = [cz, -sz, 0, sz, cz, 0, 0, 0, 1];
    return new CF([0, 0, 0], mulR(mulR(X, Y), Z));
  }
  static axes(p, right, up, back) {
    return new CF([...p], [right[0], up[0], back[0], right[1], up[1], back[1], right[2], up[2], back[2]]);
  }
  /** -Z axis points from eye to target. */
  static look(eye, target, up = [0, 1, 0]) {
    let back = v.norm(v.sub(eye, target));
    let right = v.cross(up, back);
    if (v.len(right) < 1e-5) right = v.cross([0, 0, 1], back);
    if (v.len(right) < 1e-5) right = v.cross([1, 0, 0], back);
    right = v.norm(right);
    return CF.axes(eye, right, v.cross(back, right), back);
  }
  mul(o) {
    return new CF(v.add(this.p, mulV(this.r, o.p)), mulR(this.r, o.r));
  }
  move(x, y, z) {
    return this.mul(CF.at(x, y, z));
  }
  turn(rx, ry, rz) {
    return this.mul(CF.rot(rx, ry, rz));
  }
  point(p) {
    return v.add(this.p, mulV(this.r, p));
  }
  dir(p) {
    return mulV(this.r, p);
  }
  inverse() {
    const r = this.r;
    const t = [r[0], r[3], r[6], r[1], r[4], r[7], r[2], r[5], r[8]];
    return new CF(v.mul(mulV(t, this.p), -1), t);
  }
}

/** Deterministic PRNG so every build of the place is byte-identical. */
export function rng(seed) {
  let s = seed >>> 0;
  const next = () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  return {
    next,
    range: (a, b) => a + (b - a) * next(),
    int: (a, b) => Math.floor(a + (b - a + 1) * next()),
    pick: (arr) => arr[Math.floor(next() * arr.length)],
  };
}

/** Mix two #rrggbb colours. */
export function mix(a, b, t) {
  const h = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
  const [x, y] = [h(a), h(b)];
  return '#' + x.map((c, i) => Math.round(c + (y[i] - c) * t).toString(16).padStart(2, '0')).join('');
}
export const light = (c, t = 0.25) => mix(c, '#ffffff', t);
export const dark = (c, t = 0.25) => mix(c, '#1a1030', t);
