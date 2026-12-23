// Shape builder: everything in the game is assembled from these primitives.
// Shapes: block | ball | ell (ellipsoid = Part + SpecialMesh Sphere) | cyl (axis X) | wedge
import { CF, v, dark } from './cframe.mjs';

export class Shapes {
  constructor(base = new CF()) {
    this.parts = [];
    this.base = base;
    this.defaults = {};
    this.unit = 1;
  }
  /** Run fn with a nested coordinate frame. */
  within(cf, fn) {
    const prev = this.base;
    this.base = prev.mul(cf);
    fn(this);
    this.base = prev;
    return this;
  }
  /** Run fn with extra default options for every created part. */
  opts(o, fn) {
    const prev = this.defaults;
    this.defaults = { ...prev, ...o };
    fn(this);
    this.defaults = prev;
    return this;
  }
  add(shape, size, cf, color, o = {}) {
    const p = {
      shape,
      size: size.map((n) => Math.max(0.05, Math.abs(n))),
      cf: this.base.mul(cf),
      color,
      material: 'SmoothPlastic',
      ...this.defaults,
      ...o,
    };
    delete p.rot;
    delete p.cfAt;
    this.parts.push(p);
    return p;
  }
  cfOf(c, o = {}) {
    if (c instanceof CF) return o.rot ? c.mul(CF.rot(...o.rot)) : c;
    const at = CF.at(...c);
    return o.rot ? at.mul(CF.rot(...o.rot)) : at;
  }
  box(c, s, color, o = {}) {
    return this.add('block', s, this.cfOf(c, o), color, o);
  }
  /** Ellipsoid. */
  ell(c, s, color, o = {}) {
    return this.add('ell', s, this.cfOf(c, o), color, o);
  }
  ball(c, d, color, o = {}) {
    return this.add('ball', [d, d, d], this.cfOf(c, o), color, o);
  }
  /** Vertical cylinder (Roblox cylinders run along X so we roll them by 90 degrees). */
  cyl(c, d, h, color, o = {}) {
    return this.add('cyl', [h, d, d], this.cfOf(c, o).mul(CF.rot(0, 0, 90)), color, o);
  }
  /** Cylinder whose axis runs along local Z (coins, wheels, shields facing the viewer). */
  disc(c, d, h, color, o = {}) {
    return this.add('cyl', [h, d, d], this.cfOf(c, o).mul(CF.rot(0, 90, 0)), color, o);
  }
  /** Cylinder whose axis runs along local X. */
  axle(c, d, h, color, o = {}) {
    return this.add('cyl', [h, d, d], this.cfOf(c, o), color, o);
  }
  /** Cylinder between two points. */
  seg(a, b, d, color, o = {}) {
    const mid = v.lerp(a, b, 0.5);
    const len = v.len(v.sub(b, a));
    const cf = CF.look(mid, b).mul(CF.rot(0, 90, 0));
    return this.add('cyl', [len, d, d], cf, color, o);
  }
  /** Segment with rounded end(s). */
  limb(a, b, d, color, o = {}) {
    this.seg(a, b, d, color, o);
    this.ball(b, (o.tip ?? 1) * d, o.tipColor ?? color, { ...o, tip: undefined, tipColor: undefined });
  }
  /** WedgePart: tall face at +Z, slope descends towards -Z. */
  wedge(c, s, color, o = {}) {
    return this.add('wedge', s, this.cfOf(c, o), color, o);
  }
  /** Upright isosceles triangle in the local XY plane (two wedges), base centre at c. */
  tri(c, w, h, t, color, o = {}) {
    const cf = this.cfOf(c, o);
    this.add('wedge', [t, h, w / 2], cf.mul(CF.at(-w / 4, h / 2, 0)).mul(CF.rot(0, 90, 0)), color, o);
    this.add('wedge', [t, h, w / 2], cf.mul(CF.at(w / 4, h / 2, 0)).mul(CF.rot(0, -90, 0)), color, o);
  }
  /** Polyline of cylinders with ball joints. */
  tube(points, d, color, o = {}) {
    for (let i = 0; i < points.length - 1; i++) this.seg(points[i], points[i + 1], d, color, o);
    for (let i = o.caps === false ? 1 : 0; i < points.length - (o.caps === false ? 1 : 0); i++)
      this.ball(points[i], d, color, o);
  }
  /** Five-point star made from thin ellipsoids. */
  star(c, r, t, color, o = {}) {
    const cf = this.cfOf(c, o);
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * 360;
      this.add('ell', [r * 0.62, r * 1.25, t], cf.mul(CF.rot(0, 0, a)).mul(CF.at(0, r * 0.42, 0)), color, o);
    }
  }

  // ---------------------------------------------------------------- faces
  /** Frame on the surface of an ellipsoid {c, r}; -Z is the outward normal. */
  on(E, yaw, pitch, out = 0) {
    const [ya, pa] = [(yaw * Math.PI) / 180, (pitch * Math.PI) / 180];
    const d = [Math.sin(ya) * Math.cos(pa), Math.sin(pa), -Math.cos(ya) * Math.cos(pa)];
    const p = [E.c[0] + E.r[0] * d[0], E.c[1] + E.r[1] * d[1], E.c[2] + E.r[2] * d[2]];
    const n = v.norm([d[0] / E.r[0], d[1] / E.r[1], d[2] / E.r[2]]);
    const q = v.add(p, v.mul(n, out));
    return CF.look(q, v.add(q, n));
  }
  /** Big cartoon eye. Produces a hidden eyelid part used for blinking. */
  eye(cf, r, o = {}) {
    const skin = o.skin ?? '#ffffff';
    const lx = (o.look?.[0] ?? 0) * r;
    const ly = (o.look?.[1] ?? 0) * r;
    this.ell(cf, [2 * r, 2.25 * r, 1.05 * r], o.white ?? '#ffffff', { face: true });
    let z = -0.36 * r;
    if (o.iris) {
      this.ell(cf.move(lx, ly, z), [1.45 * r, 1.6 * r, 0.5 * r], o.iris, { face: true, material: o.irisMat });
      z -= 0.12 * r;
    }
    const pw = o.slit ? 0.42 : 1.02;
    this.ell(cf.move(lx, ly, z), [pw * r, 1.28 * r, 0.44 * r], o.pupil ?? '#1b1230', { face: true });
    this.ell(cf.move(lx - 0.2 * r, ly + 0.36 * r, z - 0.17 * r), [0.44 * r, 0.44 * r, 0.24 * r], '#ffffff', { face: true, shine: true });
    if (o.half) {
      // permanent droopy lid – half closed eyes read as "smug" or "sleepy"
      this.ell(cf.move(0, r * (1.12 - o.half * 0.9), -0.05 * r), [2.2 * r, 1.5 * r, 1.45 * r], skin, { face: true });
    }
    if (o.blink !== false)
      this.ell(cf.move(0, 0, -0.06 * r), [2.12 * r, 2.35 * r, 1.42 * r], o.lid ?? dark(skin, 0.08), { blink: true, face: true });
  }
  eyes(E, yaw, pitch, r, o = {}) {
    this.eye(this.on(E, -yaw, pitch, o.out ?? 0), r, o);
    this.eye(this.on(E, yaw, pitch, o.out ?? 0), o.r2 ?? r, { ...o, look: o.look2 ?? o.look });
  }
  /** Curved smile hugging an ellipsoid. dip>0 smiles, dip<0 frowns. */
  smile(E, yaw, pitch, half, dip, d, color = '#4a1d33', n = 6, out = 0.01) {
    const pts = [];
    for (let i = 0; i <= n; i++) {
      const t = (i / n) * 2 - 1;
      pts.push(this.on(E, yaw + half * t, pitch - dip * (1 - t * t), out).p);
    }
    for (let i = 0; i < n; i++) this.seg(pts[i], pts[i + 1], d, color, { face: true });
    this.ball(pts[0], d * 1.25, color, { face: true });
    this.ball(pts[n], d * 1.25, color, { face: true });
  }
  /** Open laughing mouth. */
  mouth(cf, w, h, o = {}) {
    this.ell(cf, [w, h, Math.min(w, h) * 0.5], o.color ?? '#5a1230', { face: true });
    if (o.tongue !== false)
      this.ell(cf.move(0, -h * 0.22, -h * 0.13), [w * 0.62, h * 0.5, Math.min(w, h) * 0.34], o.tongueColor ?? '#ff6f91', { face: true });
    if (o.teeth === 1) this.box(cf.move(w * 0.1, h * 0.33, -h * 0.2), [w * 0.2, h * 0.3, 0.14], '#ffffff', { face: true });
    if (o.teeth === 2) this.box(cf.move(0, h * 0.34, -h * 0.17), [w * 0.52, h * 0.24, 0.16], '#ffffff', { face: true });
  }
  cheeks(E, yaw, pitch, s, color = '#ff8fab') {
    for (const k of [-1, 1]) this.ell(this.on(E, yaw * k, pitch, 0), [s * 1.25, s * 0.8, s * 0.35], color, { face: true });
  }
  brows(E, yaw, pitch, w, tilt, color, d = 0.2) {
    for (const k of [-1, 1]) this.ell(this.on(E, yaw * k, pitch, 0.05).turn(0, 0, tilt * k), [w, d, d], color, { face: true });
  }
  crown(c, r, h, o = {}) {
    const gold = o.gold ?? '#ffc933';
    const n = o.n ?? 6;
    const cf = this.cfOf(c, o);
    this.cyl(cf.move(0, h * 0.17, 0), r * 2, h * 0.36, gold, { reflectance: 0.12 });
    this.cyl(cf.move(0, h * 0.35, 0), r * 1.72, h * 0.06, o.velvet ?? '#d6294b');
    const gems = o.gems ?? ['#ff4d6d', '#3da9ff', '#4cd964'];
    for (let i = 0; i < n; i++) {
      const a = (i / n) * 360 + (o.phase ?? 0);
      const s = cf.mul(CF.rot(0, a, 0)).mul(CF.at(0, 0, -r * 0.88));
      this.tri(s.move(0, h * 0.3, 0), r * 0.95, h * 0.62, r * 0.2, gold, { reflectance: 0.12 });
      this.ball(s.move(0, h * 0.98, 0), r * 0.32, gems[i % gems.length]);
    }
  }
}
