// The world: island, plaza, ring conveyor, portal, Goober Machine, shops, nature, sky.
// World origin = centre of the plaza, ground level y = 0.
import { Shapes } from './lib/shapes.mjs';
import { CF, rng, light, dark, mix } from './lib/cframe.mjs';

export const RING = { radius: 34, width: 8.4, top: 1.5, portalAngle: -90, startOffset: 9, endOffset: 350 };
const TAU = Math.PI * 2;
const D2R = Math.PI / 180;
const both = (fn) => { fn(-1); fn(1); };
export const polar = (r, deg, y = 0) => [r * Math.cos(deg * D2R), y, r * Math.sin(deg * D2R)];
/** Frame at polar position whose front (-Z) looks at the plaza centre (or away from it). */
export const facing = (r, deg, inward = true, y = 0) => {
  const p = polar(r, deg, y);
  return CF.look(p, inward ? [0, y, 0] : [p[0] * 2, y, p[2] * 2]);
};

const soft = { solid: false };
const tiny = { solid: false, noShadow: true };

// ───────────────────────────────────────────────────────── nature helpers
export function tree(s, kind, cf, k = 1, r = rng(1)) {
  s.within(cf, () => {
    const ell = (c, z, col, o = {}) => s.ell(c.map((n) => n * k), z.map((n) => n * k), col, { ...soft, ...o });
    if (kind === 'round' || kind === 'apple') {
      s.cyl([0, 3.2 * k, 0], 1.7 * k, 6.4 * k, '#9a6233');
      s.ell([0, 0.3 * k, 0], [2.8 * k, 1.2 * k, 2.8 * k], '#8a5529', soft);
      ell([0, 8.6, 0], [8.6, 7.2, 8.6], '#5cc24a');
      ell([-2.6, 7.6, 1.2], [5.6, 4.8, 5.6], '#4fb040');
      ell([2.7, 7.4, -0.8], [5.4, 4.8, 5.4], '#4fb040');
      ell([0.8, 10.8, -0.6], [5.6, 4.6, 5.6], '#74d65f');
      ell([-1.6, 10.4, -1.8], [3.2, 2.2, 3.0], '#93e67c');
      if (kind === 'apple') [[-3.6, 8.4, -2.6], [0.4, 7.4, -4.0], [3.4, 9.2, -2.2], [2.4, 6.6, 3.4], [-2.8, 10.6, 2.6]].forEach((p) => s.ball(p.map((n) => n * k), 1.15 * k, '#ff4757', soft));
    } else if (kind === 'pine') {
      s.cyl([0, 1.8 * k, 0], 1.5 * k, 3.6 * k, '#8a5529');
      [[4.6, 8.6, 4.0], [7.2, 7.2, 3.8], [9.6, 5.7, 3.6], [11.8, 4.1, 3.4], [13.7, 2.5, 3.2]].forEach(([y, d, h], i) => ell([0, y, 0], [d, h, d], i % 2 ? '#38a867' : '#2f9659'));
    } else if (kind === 'blossom') {
      s.seg([0, 0, 0], [0.5 * k, 4 * k, 0], 1.4 * k, '#8d5a4a');
      s.seg([0.5 * k, 3.6 * k, 0], [-1.6 * k, 7 * k, 0.4 * k], 0.9 * k, '#8d5a4a', soft);
      s.seg([0.5 * k, 3.6 * k, 0], [2.4 * k, 7 * k, -0.4 * k], 0.9 * k, '#8d5a4a', soft);
      ell([0.3, 9.4, 0], [8.0, 5.8, 7.8], '#ffa6cf');
      ell([-3.0, 8.0, 0.6], [5.6, 4.4, 5.4], '#ff8fc1');
      ell([3.4, 8.1, -0.6], [5.4, 4.4, 5.2], '#ff8fc1');
      ell([-0.6, 11.4, -0.8], [4.8, 3.4, 4.6], '#ffc4e0');
    } else if (kind === 'candy') {
      s.cyl([0, 3.4 * k, 0], 1.1 * k, 6.8 * k, '#ffffff');
      [1.2, 2.9, 4.6, 6.2].forEach((y) => s.cyl([0, y * k, 0], 1.18 * k, 0.6 * k, '#ff5fa2', soft));
      s.disc([0, 9.4 * k, 0], 6.4 * k, 1.5 * k, '#ff7ad0', soft);
      s.disc([0, 9.4 * k, 0], 4.6 * k, 1.7 * k, '#fff0fa', soft);
      s.disc([0, 9.4 * k, 0], 2.8 * k, 1.9 * k, '#7fe3ff', soft);
      s.disc([0, 9.4 * k, 0], 1.2 * k, 2.1 * k, '#ffd23f', soft);
    } else if (kind === 'palm') {
      s.tube([[0, 0, 0], [0.5 * k, 3 * k, 0], [1.3 * k, 6 * k, 0], [2.4 * k, 8.6 * k, 0]], 1.05 * k, '#b98046');
      for (let i = 0; i < 7; i++) s.add('ell', [1.5 * k, 0.35 * k, 5.4 * k], CF.at(2.4 * k, 8.9 * k, 0).mul(CF.rot(0, i * 51.4, 0)).mul(CF.rot(-18, 0, 0)).mul(CF.at(0, -0.3 * k, -2.5 * k)), i % 2 ? '#3fb457' : '#58cf68', soft);
      both((q) => s.ball([(2.4 + 0.5 * q) * k, 8.3 * k, -0.4 * k], 0.95 * k, '#7a4a22', soft));
    }
  });
}
export function bush(s, p, k = 1, col = '#4fb040', berries) {
  s.ell([p[0], p[1] + 1.0 * k, p[2]], [3.6 * k, 2.8 * k, 3.4 * k], col, soft);
  s.ell([p[0] + 1.6 * k, p[1] + 0.75 * k, p[2] + 0.4 * k], [2.6 * k, 2.0 * k, 2.5 * k], light(col, 0.14), soft);
  s.ell([p[0] - 1.5 * k, p[1] + 0.7 * k, p[2] - 0.3 * k], [2.4 * k, 1.9 * k, 2.4 * k], dark(col, 0.08), soft);
  if (berries) [[0.6, 2.0, -1.1], [-0.9, 1.7, -1.1], [1.7, 1.3, -0.9]].forEach(([x, y, z]) => s.ball([p[0] + x * k, p[1] + y * k, p[2] + z * k], 0.5 * k, berries, tiny));
}
export function flower(s, p, col, k = 1) {
  s.cyl([p[0], p[1] + 0.55 * k, p[2]], 0.16 * k, 1.1 * k, '#3f9e3a', tiny);
  s.ell([p[0], p[1] + 1.15 * k, p[2]], [1.25 * k, 0.26 * k, 0.5 * k], col, tiny);
  s.ell([p[0], p[1] + 1.15 * k, p[2]], [0.5 * k, 0.26 * k, 1.25 * k], col, tiny);
  s.ell([p[0], p[1] + 1.2 * k, p[2]], [0.46 * k, 0.34 * k, 0.46 * k], '#ffd23f', tiny);
}
export function tuft(s, p, k = 1) {
  [[-0.25, 16], [0, 0], [0.25, -16]].forEach(([x, a], i) => s.ell([p[0] + x * k, p[1] + 0.42 * k, p[2]], [0.24 * k, (i === 1 ? 1.2 : 0.95) * k, 0.24 * k], '#58b944', { ...tiny, rot: [0, 0, a] }));
}
function rock(s, p, k, col = '#b9bfd1') {
  s.ell([p[0], p[1] + 0.6 * k, p[2]], [3.2 * k, 2.2 * k, 2.7 * k], col);
  s.ell([p[0] + 1.3 * k, p[1] + 0.4 * k, p[2] + 0.5 * k], [2.0 * k, 1.4 * k, 1.8 * k], dark(col, 0.12));
}
function cloud(s, p, k) {
  [[0, 0, 0, 17, 8.5, 10], [8, -0.8, 1, 12, 6.5, 8], [-8.5, -1, -1, 12, 6, 8], [3.6, 3.2, 0.5, 10, 7, 7.5], [-3.8, 2.7, -0.5, 9, 6, 7]].forEach(([x, y, z, a, b, c]) =>
    s.ell([p[0] + x * k, p[1] + y * k, p[2] + z * k], [a * k, b * k, c * k], '#ffffff', tiny));
}
export function lamp(s, cf, col = '#8a4dff', glow = '#fff2b0') {
  // the head hangs above eye level, so lamps never cover the conveyor
  s.within(cf, () => {
    s.cyl([0, 0.4, 0], 1.7, 0.8, dark(col, 0.2));
    s.cyl([0, 5.7, 0], 0.55, 10.2, col);
    s.cyl([0, 10.9, 0], 1.3, 0.35, '#ffc933', soft);
    s.ball([0, 11.95, 0], 1.95, glow, { ...soft, material: 'Neon', light: { color: '#ffe9a8', range: 18, brightness: 0.7 } });
    s.ell([0, 13.0, 0], [1.5, 0.6, 1.5], '#ffc933', soft);
  });
}
/** Sign board: post(s) + plank with text on both sides. */
export function board(s, cf, w, h, y, text, o = {}) {
  s.within(cf, () => {
    const col = o.color ?? '#8a4dff';
    if (o.posts !== false) both((k) => s.cyl([k * w * 0.36, y / 2, 0.1], 0.5, y, o.post ?? '#9a6233'));
    s.box([0, y, 0.1], [w + 0.7, h + 0.7, 0.55], dark(col, 0.35), o.solid === false ? soft : {});
    s.box([0, y, 0], [w, h, 0.65], col, { name: o.name ?? 'Board', gui: { text, faces: o.faces ?? ['Front'], ...o.gui } , ...(o.solid === false ? soft : {}) });
  });
}

/** Simple shopkeeper blob. */
function keeper(s, cf, col, hat) {
  s.within(cf, () => {
    s.ell([0, 2.5, 0], [3.3, 4.6, 3.0], col);
    const E = { c: [0, 2.9, 0], r: [1.65, 2.3, 1.5] };
    both((k) => s.ell([1.75 * k, 2.3, -0.5], [0.9, 0.8, 1.5], col, { rot: [0, 0, 20 * k] }));
    both((k) => {
      const e = s.on(E, 24 * k, 14);
      s.ell(e, [1.05, 1.2, 0.5], '#ffffff', tiny);
      s.ell(e.move(0, 0, -0.2), [0.5, 0.65, 0.22], '#1b1230', tiny);
      s.ball(e.move(-0.1, 0.2, -0.3), 0.18, '#ffffff', tiny);
    });
    s.ell(s.on(E, 0, -8), [0.95, 0.62, 0.3], '#5a1230', tiny);
    s.ell(s.on(E, 0, -10).move(0, -0.06, -0.08), [0.6, 0.3, 0.2], '#ff6f91', tiny);
    if (hat === 'chef') {
      s.cyl([0, 5.0, 0], 2.0, 0.9, '#ffffff', soft);
      [[0, 5.9, 0, 1.9], [-0.7, 5.75, 0, 1.4], [0.7, 5.75, 0, 1.4]].forEach(([x, y, z, d]) => s.ball([x, y, z], d, '#ffffff', soft));
    } else {
      s.cyl([0, 4.75, 0], 3.0, 0.24, '#ffc933', soft);
      s.ell([0, 5.0, 0], [2.3, 2.0, 2.3], '#ffc933', soft);
      s.ball([0, 5.75, -0.75], 0.7, '#ffffff', { ...soft, material: 'Neon' });
    }
  });
}

function stall(s, cf, o) {
  s.within(cf, () => {
    s.box([0, 0.25, 0], [15, 0.5, 10], light(o.col, 0.65));
    s.box([0, 0.5, 0], [14, 0.16, 9], light(o.col, 0.8));
    s.box([0, 2.0, -3.2], [12.5, 3.0, 1.8], o.col);
    s.box([0, 3.65, -3.3], [13.4, 0.4, 2.6], '#ffffff');
    [-4.8, -2.4, 0, 2.4, 4.8].forEach((x, i) => s.box([x, 2.0, -4.15], [1.5, 2.2, 0.16], i % 2 ? '#ffffff' : light(o.col, 0.35), soft));
    [[-6.3, -3.4], [6.3, -3.4], [-6.3, 3.6], [6.3, 3.6]].forEach(([x, z]) => s.cyl([x, 5.2, z], 0.62, 9.6, '#ffffff'));
    s.box([0, 5.2, 4.1], [13.2, 9.4, 0.5], light(o.col, 0.5));
    [2.6, 5.2, 7.6].forEach((y) => s.box([0, y, 3.5], [11.6, 0.28, 1.0], '#b9793f', soft));
    // striped awning
    for (let i = 0; i < 9; i++) {
      s.box([-6.8 + i * 1.7, 10.3, -0.8], [1.7, 0.42, 10.4], i % 2 ? '#ffffff' : o.col, { rot: [-10, 0, 0], solid: false });
      s.ell([-6.8 + i * 1.7, 9.15, -5.9], [1.7, 1.9, 0.42], i % 2 ? '#ffffff' : o.col, soft);
    }
    board(s, CF.at(0, 0, -4.6), 12, 3.2, 13.1, o.title, { posts: false, color: o.sign ?? o.col, solid: false, faces: ['Front', 'Back'] });
    both((k) => s.cyl([4.4 * k, 11.4, -4.3], 0.4, 2.2, '#ffffff', soft));
    keeper(s, CF.at(0, 0.5, 0.4), o.npc, o.hat);
    o.goods?.(s);
  });
}

export function buildMap() {
  const R = rng(20260);
  const groups = [];
  const animated = [];
  const group = (name, fn, folder = 'Map') => {
    const s = new Shapes();
    fn(s);
    groups.push({ name, parts: s.parts, folder });
  };
  /** Decorations the client moves gently: attrs SpinX/SpinY/SpinZ (deg/s), Bob, BobSpeed, SwayZ, SwaySpeed */
  const anim = (name, pivot, attrs, fn) => {
    const s = new Shapes(pivot);
    fn(s);
    animated.push({ name, pivot, attrs, parts: s.parts.map((p) => ({ ...p, solid: false })) });
  };

  // ───────────────────────────────────────────────────────── island
  group('Ground', (s) => {
    s.cyl([0, -30.5, 0], 2000, 40, '#37b6f0', { solid: false, noShadow: true, name: 'Ocean' });
    s.cyl([0, -9.2, 0], 440, 3, '#7fd8f7', { solid: false, noShadow: true, name: 'Shallows' });
    s.cyl([0, -7.4, 0], 412, 11, '#ffe6ac', { name: 'Beach' });
    s.cyl([0, -4.0, 0], 380, 8, '#6fcf4d', { name: 'Grass' });
    // soft two-tone lawn
    s.cyl([0, 0.02, 0], 300, 0.1, '#7ad958', { solid: false, noShadow: true });
    for (let i = 0; i < 34; i++) {
      const p = polar(R.range(72, 146), R.range(0, 360));
      const d = R.range(8, 22);
      s.cyl([p[0], 0.08 + (i % 5) * 0.02, p[2]], d, 0.1, i % 2 ? '#86e362' : '#6ccb49', tiny);
    }
  });

  group('Plaza', (s) => {
    s.cyl([0, 0.02, 0], 128, 0.3, '#ffffff', { solid: false });
    s.cyl([0, 0.06, 0], 124.5, 0.32, '#ffb8d9', { solid: false });
    s.cyl([0, 0.1, 0], 122, 0.34, '#fff1dc', { solid: false });
    // two rings of alternating tiles
    [[44.6, 10.6, 28, 0], [55.4, 10.2, 36, 1]].forEach(([r, w, n, o]) => {
      for (let i = 0; i < n; i++) {
        const a = (i / n) * 360;
        const up = (i + o) % 2;
        s.box(facing(r, a).move(0, 0.24 + up * 0.03, 0), [((TAU * (r + w / 2)) / n) * 0.985, 0.12, w], up ? '#ffe2bd' : '#fff6e8', { solid: false, noShadow: true });
      }
    });
    s.cyl([0, 0.3, 0], 58, 0.4, '#ff9fce', { solid: false });
    s.cyl([0, 0.34, 0], 55, 0.42, '#ffe3f1', { solid: false });
    s.cyl([0, 0.38, 0], 42, 0.44, '#ffb8d9', { solid: false });
    s.cyl([0, 0.42, 0], 39.5, 0.46, '#fff3f9', { solid: false });
    for (let i = 0; i < 16; i++) s.ell(facing(24.3, i * 22.5 + 11).move(0, 0.56, 0), [2.6, 0.12, 2.6], i % 2 ? '#ff9fce' : '#ffd23f', tiny);
    // one path to every base
    for (let i = 0; i < 8; i++) {
      s.box(facing(64.2, i * 45).move(0, 0.12, 0), [13.4, 0.4, 7.4], '#ffb8d9', { solid: false });
      s.box(facing(64.2, i * 45).move(0, 0.18, 0), [11.6, 0.44, 7.6], '#fff1dc', { solid: false });
    }
  });

  // ───────────────────────────────────────────────────────── conveyor
  group('Track', (s) => {
    const n = 48;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * 360;
      const arc = (r) => ((TAU * r) / n) * 1.02;
      s.box(facing(RING.radius, a).move(0, 0.62, 0), [arc(38.6), 1.24, 9.6], '#4b2a86', { name: 'Belt', belt: true });
      s.box(facing(29.2, a).move(0, 1.0, 0), [arc(29.6), 2.0, 1.0], i % 2 ? '#ff5fa2' : '#ffd23f', { name: 'Rail' });
      s.box(facing(38.8, a).move(0, 1.0, 0), [arc(39.3), 2.0, 1.0], i % 2 ? '#ff5fa2' : '#ffd23f', { name: 'Rail' });
      s.box(facing(29.2, a).move(0, 2.1, 0), [arc(29.7), 0.26, 0.62], '#ffffff', { ...tiny, name: 'Glow', material: 'Neon' });
      s.box(facing(38.8, a).move(0, 2.1, 0), [arc(39.3), 0.26, 0.62], '#ffffff', { ...tiny, name: 'Glow', material: 'Neon' });
    }
    for (let i = 0; i < 24; i++) {
      const a = (i / 24) * 360 + 7.5;
      if (Math.abs(((a + 90 + 180) % 360) - 180) < 14) continue;
      s.cyl(polar(39.9, a, 0.9), 0.9, 1.8, '#8a4dff', soft);
      s.ball(polar(39.9, a, 2.2), 1.15, ['#7cf3ff', '#ffe14d', '#ff8fd0'][i % 3], { ...tiny, name: 'Bulb', material: 'Neon' });
    }
  }, 'Conveyor');

  // moving belt surface – 72 slats + chevrons, spun by the client around Y
  const belt = new Shapes();
  for (let i = 0; i < 72; i++) {
    const a = (i / 72) * 360;
    belt.box(facing(RING.radius, a).move(0, 1.36, 0), [2.86, 0.28, 8.3], i % 2 ? '#7a4be0' : '#8f63f2', tiny);
    if (i % 3 === 0) {
      // travel direction (+angle) is +X in the inward-facing frame's left-hand side
      const f = facing(RING.radius, a).move(0, 1.53, 0);
      both((k) => belt.box(f.move(0.05, 0, 1.15 * k).turn(0, 42 * k, 0), [0.62, 0.08, 3.1], '#ffe14d', { ...tiny, material: 'Neon' }));
    }
  }

  // ───────────────────────────────────────────────────────── portal
  const portalCF = CF.look(polar(RING.radius, RING.portalAngle), [10, 0, -RING.radius]);
  group('Portal', (s) => {
    s.within(portalCF, () => {
      const c = [0, 8.0, 0];
      const N = 22;
      for (let i = 0; i < N; i++) {
        const a = (i / N) * 360;
        s.add('ell', [4.4, 3.3, 3.8], CF.at(...c).mul(CF.rot(0, 0, a)).mul(CF.at(0, 8.4, 0)), i % 2 ? '#8a4dff' : '#9d68ff', { solid: false });
        if (i % 2 === 0) s.add('ell', [1.9, 1.3, 4.4], CF.at(...c).mul(CF.rot(0, 0, a)).mul(CF.at(0, 8.7, 0)), '#ffd23f', { solid: false });
      }
      // pedestals
      both((k) => {
        s.cyl([10.2 * k, 1.1, 0], 6.2, 2.2, '#5b2bd6');
        s.cyl([10.2 * k, 2.5, 0], 5.2, 0.7, '#ffd23f');
        s.cyl([10.6 * k, 5.0, 0], 3.2, 4.6, '#8a4dff');
        s.cyl([10.6 * k, 7.5, 0], 3.9, 0.6, '#ffd23f');
        s.ball([10.9 * k, 9.4, 0], 3.3, '#7cf3ff', { material: 'Neon', solid: false, light: { color: '#7cf3ff', range: 18, brightness: 1.4 } });
      });
      // two-faced portal mascot sitting on top, looking both ways
      const E = { c: [0, 19.3, 0], r: [4.3, 3.7, 3.6] };
      s.ell(E.c, [8.6, 7.4, 7.2], '#ff6fb5', soft);
      both((k) => s.ell([3.4 * k, 16.9, 0], [3.4, 2.2, 4.4], '#ff6fb5', soft));
      for (const yaw of [0, 180]) {
        both((k) => {
          const e = s.on(E, yaw + 25 * k, 12);
          s.ell(e, [2.5, 2.9, 1.2], '#ffffff', tiny);
          s.ell(e.move(0, -0.1, -0.5), [1.25, 1.6, 0.5], '#1b1230', tiny);
          s.ball(e.move(-0.3, 0.4, -0.75), 0.5, '#ffffff', tiny);
          s.ell(s.on(E, yaw + 48 * k, -8), [1.3, 0.8, 0.4], '#ff3f8f', tiny);
        });
        const m = s.on(E, yaw, -14);
        s.ell(m, [3.0, 1.9, 0.8], '#5a1230', tiny);
        s.ell(m.move(0, -0.4, -0.3), [1.9, 0.9, 0.5], '#ff9fc0', tiny);
        s.box(m.move(0.4, 0.62, -0.36), [0.62, 0.6, 0.2], '#ffffff', tiny);
      }
      s.opts(soft, () => s.crown([0, 22.7, 0], 2.6, 3.2, { n: 7 }));
    });
  }, 'Conveyor');
  anim('PortalSwirl', portalCF.mul(CF.at(0, 8.0, 0)), { SpinZ: 95 }, (s) => {
    s.disc([0, 0, 0], 14.6, 0.5, '#5b2bd6', { material: 'Neon', transparency: 0.12, noShadow: true });
    for (let arm = 0; arm < 4; arm++)
      for (let i = 0; i < 7; i++) {
        const a = arm * 90 + i * 21, r = 0.9 + i * 0.92;
        s.add('ell', [1.0 + i * 0.36, 0.62 + i * 0.08, 0.9], CF.rot(0, 0, a).mul(CF.at(0, r, 0)).mul(CF.rot(0, 0, 26)), ['#ff7af0', '#7cf3ff', '#ffe14d', '#ffffff'][arm], { material: 'Neon', noShadow: true });
      }
    s.disc([0, 0, 0], 1.8, 1.1, '#ffffff', { material: 'Neon', noShadow: true });
  });

  // ───────────────────────────────────────────────────────── the Goober Machine
  group('GooberMachine', (s) => {
    s.cyl([0, 0.8, 0], 27, 0.7, '#ffffff');
    s.cyl([0, 1.3, 0], 24, 0.8, '#c9b0ff');
    s.cyl([0, 1.9, 0], 21, 0.8, '#ffffff');
    s.cyl([0, 2.7, 0], 16.4, 1.2, '#ffc933');
    s.cyl([0, 4.9, 0], 15.0, 3.6, '#ff5fa2');
    s.cyl([0, 8.0, 0], 14.0, 3.0, '#ff6fae');
    s.cyl([0, 10.7, 0], 13.2, 2.8, '#ff82ba');
    s.cyl([0, 12.6, 0], 15.0, 1.2, '#ffc933');
    s.cyl([0, 13.6, 0], 13.4, 1.0, '#8a4dff');
    s.cyl([0, 14.4, 0], 14.8, 0.8, '#ffc933');
    s.ball([0, 22.4, 0], 19, '#d9f4ff', { transparency: 0.74, solid: false, noShadow: true, name: 'Glass' });
    s.ell([-4.2, 27.4, -6.1], [4.6, 2.2, 0.5], '#ffffff', { rot: [-38, 33, 22], transparency: 0.25, ...tiny });
    s.cyl([0, 31.2, 0], 10, 1.2, '#ffc933', soft);
    s.cyl([0, 32.2, 0], 7.6, 1.2, '#ff5fa2', soft);
    s.opts(soft, () => s.crown([0, 32.7, 0], 3.3, 4.2, { n: 8 }));
    s.ball([0, 38.0, 0], 2.8, '#7cf3ff', { material: 'Neon', solid: false, name: 'Beacon', light: { color: '#7cf3ff', range: 30, brightness: 2 } });
    for (let q = 0; q < 4; q++) {
      s.within(CF.rot(0, q * 90 + 45, 0), () => {
        // chute with a gold rim
        s.disc([0, 4.7, -7.35], 4.0, 0.7, '#ffc933', soft);
        s.disc([0, 4.7, -7.55], 3.1, 0.7, '#3a1a4d', soft);
        s.ell([0, 3.35, -8.5], [3.4, 0.8, 2.6], '#ffc933', soft);
        s.disc([0, 8.7, -7.0], 2.6, 0.7, '#ffffff', soft);
        s.disc([0, 8.7, -7.25], 1.9, 0.7, '#ffc933', soft);
        s.box([0, 8.7, -7.75], [2.7, 0.55, 0.45], '#ff3f6e', { ...soft, rot: [0, 0, 35] });
        s.ball([0, 8.7, -7.95], 0.8, '#ffffff', soft);
      });
      s.within(CF.rot(0, q * 90, 0), () => {
        both((k) => s.ball([2.6 * k, 5.0, -7.45], 0.8, q % 2 ? '#7cf3ff' : '#ffe14d', { ...tiny, material: 'Neon' }));
        s.ball([0, 5.0, -7.5], 0.9, '#ffffff', { ...tiny, material: 'Neon' });
        board(s, CF.at(0, 0, -7.3), 11.5, 2.7, 9.4, 'STEAL A GOOBER', { posts: false, color: '#7a35ff', solid: false, name: 'Title', gui: { color: '#ffe14d', scaleFont: true } });
      });
    }
  });
  anim('MachineCapsules', CF.at(0, 22.4, 0), { SpinY: 9 }, (s) => {
    const cols = ['#ff5a6e', '#ffb020', '#ffe14d', '#5fd35a', '#3bc9f5', '#8f63f2', '#ff7ad0', '#ff8a3d'];
    let k = 0;
    [[-6.4, 1, 0], [-5.4, 6, 4.4], [-3.0, 9, 6.6], [-0.4, 9, 7.2], [-1.9, 4, 2.9], [1.6, 4, 4.2]].forEach(([y, n, r], L) => {
      for (let i = 0; i < n; i++) {
        const a = (i / n) * 360 + L * 23;
        const p = polar(r, a, y);
        const c = cols[k++ % cols.length];
        s.ball(p, 3.05, c, { noShadow: true });
        if (r > 4) {
          const f = CF.look(p, [p[0] * 2, p[1], p[2] * 2]);
          both((q) => s.ell(f.move(0.48 * q, 0.35, -1.42), [0.5, 0.68, 0.26], '#1b1230', { noShadow: true }));
          s.ell(f.move(0, -0.4, -1.46), [0.62, 0.3, 0.2], '#5a1230', { noShadow: true });
        }
      }
    });
  });

  // ───────────────────────────────────────────────────────── leaderboards + stage
  const screens = [['Board1', 90, 'RICHEST', '#ff9d2e'], ['Board2', 210, 'BEST THIEVES', '#ff4d6d'], ['Board3', 330, 'EVENTS', '#3da9ff']];
  group('Leaderboards', (s) => {
    screens.forEach(([name, a, title, col]) => {
      s.within(facing(20.6, a, false, 0.6), () => {
        both((k) => {
          s.cyl([6.6 * k, 6.2, 0.4], 1.1, 12, '#ffffff');
          s.ball([6.6 * k, 12.6, 0.4], 1.9, '#ffc933', soft);
          s.cyl([6.6 * k, 0.4, 0.4], 2.4, 0.8, col);
        });
        s.box([0, 7.0, 0.35], [13.6, 9.6, 0.9], dark(col, 0.25));
        s.box([0, 7.0, 0], [12.6, 8.7, 0.9], '#2a1a52', { name, gui: { text: title, faces: ['Front'], kind: 'screen' } });
        s.box([0, 12.4, 0.3], [9.4, 1.8, 1.1], col, soft);
        s.star([0, 13.4, -0.4], 0.9, 0.6, '#ffe14d', soft);
        s.ell([0, 1.9, 0.4], [11, 1.0, 0.9], col, soft);
      });
    });
  });
  group('EventStage', (s) => {
    // three spotlights around the machine used by event effects
    [30, 150, 270].forEach((a, i) => {
      s.within(facing(17.5, a, false, 0.6), () => {
        s.cyl([0, 0.3, 0], 4.2, 0.6, '#8a4dff');
        s.cyl([0, 0.65, 0], 3.3, 0.24, ['#7cf3ff', '#ffe14d', '#ff8fd0'][i], { ...tiny, material: 'Neon', name: 'StageLight' });
      });
    });
    s.box([0, 40, 0], [118, 1, 118], '#ffffff', { solid: false, noShadow: true, transparency: 1, name: 'FoodRainArea' });
  }, 'EventAreas');

  // ───────────────────────────────────────────────────────── shops & attractions (gaps between bases)
  const gap = (i) => 22.5 + i * 45;
  const spot = (i, r = 56) => facing(r, gap(i)).mul(CF.at(0, 0.3, 0));
  group('UpgradeShop', (s) => stall(s, spot(0), {
    col: '#3da9ff', title: 'UPGRADES', npc: '#ffe14d', hat: 'helmet',
    goods: (g) => {
      [[-4, 5.9], [0, 5.9], [4, 5.9], [-4, 3.3], [4, 3.3]].forEach(([x, y], i) => g.box([x, y, 3.3], [1.5, 1.1, 1.0], ['#ff5fa2', '#ffd23f', '#4cd964', '#ff8a3d', '#8a4dff'][i], soft));
      g.seg([-3.6, 4.0, -3.3], [-2.2, 4.6, -3.6], 0.3, '#9a6233', soft);
      g.box([-3.9, 4.15, -3.3], [0.8, 0.7, 1.3], '#8f9bb8', { ...soft, rot: [0, 0, 24] });
      g.cyl([3.4, 4.3, -3.4], 1.5, 0.9, '#ffc933', soft);
    },
  }), 'Shops');
  group('BoostShop', (s) => stall(s, spot(2), {
    col: '#ff5fa2', title: 'GOOBER SHOP', npc: '#7cf3b0', hat: 'chef',
    goods: (g) => {
      [[-4.2, '#ff4d6d'], [-2.1, '#4cd964'], [2.3, '#3da9ff'], [4.3, '#ffb020']].forEach(([x, c]) => {
        g.ball([x, 4.7, -3.3], 1.35, c, { ...soft, transparency: 0.1 });
        g.cyl([x, 5.55, -3.3], 0.5, 0.8, '#ffffff', soft);
        g.cyl([x, 6.0, -3.3], 0.62, 0.3, '#9a6233', soft);
        g.ell([x - 0.25, 5.0, -3.85], [0.32, 0.42, 0.14], '#ffffff', tiny);
      });
      [[-4, 6.1, '#ffd23f'], [-1, 6.1, '#8a4dff'], [3, 6.1, '#ff7ad0'], [-3, 3.5, '#7cf3ff'], [2.4, 3.5, '#4cd964']].forEach(([x, y, c]) => g.ball([x, y, 3.3], 1.3, c, soft));
    },
  }), 'Shops');
  group('RebirthShrine', (s) => {
    s.within(spot(4, 57), () => {
      s.cyl([0, 0.3, 0], 15, 0.6, '#fff3cf');
      s.cyl([0, 0.8, 0], 12, 0.7, '#ffd76b');
      s.cyl([0, 1.4, 0], 9, 0.7, '#ffffff');
      s.cyl([0, 2.9, 0], 5.4, 2.6, '#ffc933');
      s.cyl([0, 4.4, 0], 6.2, 0.5, '#ffffff');
      // golden goober statue
      const E = { c: [0, 7.6, 0], r: [2.3, 2.7, 2.1] };
      s.ell(E.c, [4.6, 5.6, 4.2], '#ffc222', { reflectance: 0.15 });
      both((k) => {
        s.ell([2.4 * k, 8.4, -0.3], [1.1, 2.6, 1.1], '#ffc222', { rot: [0, 0, 34 * k], reflectance: 0.15, solid: false });
        s.ell(s.on(E, 24 * k, 14), [1.3, 1.5, 0.6], '#fff6d8', tiny);
        s.ell(s.on(E, 24 * k, 14).move(0, 0, -0.26), [0.6, 0.8, 0.26], '#6b4423', tiny);
      });
      s.ell(s.on(E, 0, -10), [1.7, 1.0, 0.4], '#6b4423', tiny);
      s.opts(soft, () => s.crown([0, 10.1, 0], 1.5, 1.8, { gold: '#fff0a8' }));
      [45, 135, 225, 315].forEach((a, i) => {
        const p = polar(5.7, a);
        s.cyl([p[0], 3.4, p[2]], 0.9, 5.4, '#ffffff');
        s.cyl([p[0], 6.3, p[2]], 1.4, 0.4, '#ffc933', soft);
        s.ball([p[0], 7.3, p[2]], 1.4, ['#ff7af0', '#7cf3ff'][i % 2], { ...soft, material: 'Neon' });
      });
      board(s, CF.at(0, 0, -6.4), 7, 1.9, 2.6, 'REBIRTH', { color: '#ff9d2e', posts: false });
    });
  }, 'Shops');
  anim('RebirthHalo', spot(4, 57).mul(CF.at(0, 13.6, 0)), { SpinY: 40, Bob: 0.4, BobSpeed: 1.6 }, (s) => {
    for (let i = 0; i < 14; i++) s.add('ell', [1.7, 0.42, 0.62], CF.rot(0, (i / 14) * 360, 0).mul(CF.at(0, 0, -3.1)), i % 2 ? '#fff0a8' : '#ffd23f', { material: 'Neon', noShadow: true });
    for (let i = 0; i < 5; i++) s.star(CF.rot(0, i * 72, 0).mul(CF.at(0, 0.9, -3.1)), 0.42, 0.26, '#ffffff', { material: 'Neon', noShadow: true });
  });
  group('CollectionBook', (s) => {
    s.within(spot(3, 57), () => {
      s.cyl([0, 0.3, 0], 13, 0.6, '#e4d6ff');
      s.cyl([0, 0.75, 0], 10.5, 0.5, '#ffffff');
      s.cyl([0, 2.2, 0.6], 3.2, 2.8, '#8a4dff');
      s.cyl([0, 3.7, 0.6], 4.6, 0.5, '#ffc933');
      s.within(CF.at(0, 5.8, 0.6).mul(CF.rot(-50, 0, 0)), () => {
        both((k) => {
          s.box([3.0 * k, 0, 0.35], [6.2, 0.5, 8.0], '#7a35ff', { rot: [0, 0, 7 * k] });
          s.box([2.85 * k, 0.45, 0.35], [5.5, 0.6, 7.2], '#fffaf0', { rot: [0, 0, 7 * k] });
          s.box([2.8 * k, 0.82, 1.9], [3.6, 0.1, 3.0], k < 0 ? '#ffe14d' : '#7cf3ff', { ...tiny, rot: [0, 0, 7 * k] });
          s.ell([2.8 * k, 1.05, 1.9], [2.2, 0.5, 2.2], k < 0 ? '#ff7ad0' : '#5fd35a', { ...tiny, rot: [0, 0, 7 * k] });
          both((q) => s.ell([2.8 * k + 0.42 * q, 1.32, 2.1], [0.42, 0.14, 0.58], '#1b1230', tiny));
          [-0.6, -1.4, -2.2].forEach((z, i) => s.box([2.8 * k, 0.82, z], [3.8 - i * 0.7, 0.1, 0.4], '#cbb9ec', { ...tiny, rot: [0, 0, 7 * k] }));
        });
        s.box([0.2, 0.5, -4.4], [0.9, 0.12, 2.0], '#ff4d6d', tiny);
      });
      both((k) => {
        s.cyl([5.4 * k, 1.6, 1.6], 1.6, 2.2, '#ffc933');
        s.ball([5.4 * k, 3.5, 1.6], 2.0, k < 0 ? '#ff7ad0' : '#7cf3ff');
        both((q) => s.ell([5.4 * k + 0.35 * q, 3.7, 0.68], [0.36, 0.5, 0.2], '#1b1230', tiny));
      });
      board(s, CF.at(0, 0, -5.4), 8.4, 1.9, 2.5, 'COLLECTION', { color: '#8a4dff', posts: false });
    });
  }, 'Shops');
  // fountain
  for (const i of [1, 5]) {
    group('Fountain' + i, (s) => {
      s.within(spot(i, 57), () => {
        s.cyl([0, 0.8, 0], 14, 1.6, '#ffffff');
        s.cyl([0, 1.2, 0], 12.4, 1.1, '#59cbf5', soft);
        s.cyl([0, 2.2, 0], 3.2, 3.6, '#e4d6ff');
        s.cyl([0, 4.2, 0], 7.4, 0.8, '#ffffff');
        s.cyl([0, 4.5, 0], 6.3, 0.5, '#7fdcff', soft);
        s.cyl([0, 5.6, 0], 1.8, 2.6, '#e4d6ff');
        s.ell([0, 8.2, 0], [3.6, 3.8, 3.4], i === 1 ? '#ff8fc1' : '#8fe37a', { name: 'Spout', fountain: true });
        const E = { c: [0, 8.2, 0], r: [1.8, 1.9, 1.7] };
        both((k) => {
          s.ell(s.on(E, 25 * k, 12), [0.95, 1.1, 0.45], '#ffffff', tiny);
          s.ell(s.on(E, 25 * k, 12).move(0, 0, -0.18), [0.45, 0.6, 0.2], '#1b1230', tiny);
        });
        s.ell(s.on(E, 0, -12), [0.8, 0.8, 0.4], '#5a1230', tiny);
        for (let q = 0; q < 8; q++) s.ball(polar(6.6, q * 45, 1.75), 1.0, q % 2 ? '#ffc933' : '#ff8fc1', soft);
        [-58, 58].forEach((a) => s.within(CF.rot(0, a, 0).mul(CF.at(0, 0, -10.5)), () => bench(s)));
      });
    });
  }
  // trampoline and info corner
  group('Trampoline', (s) => {
    s.within(spot(6, 57), () => {
      s.cyl([0, 0.9, 0], 13, 1.0, '#ff8a3d');
      s.cyl([0, 1.05, 0], 11.4, 1.0, '#ffffff');
      s.cyl([0, 1.2, 0], 10.4, 1.0, '#3a2a63', { name: 'Trampoline' });
      s.cyl([0, 1.26, 0], 5.6, 1.0, '#7cf3ff', soft);
      s.cyl([0, 1.3, 0], 3.4, 1.0, '#3a2a63', soft);
      for (let q = 0; q < 8; q++) {
        const p = polar(6.2, q * 45 + 22);
        s.cyl([p[0], 0.4, p[2]], 0.8, 1.3, '#ffc933', soft);
        s.ball([p[0], 1.7, p[2]], 0.95, ['#ff5fa2', '#4cd964', '#3da9ff', '#ffd23f'][q % 4], soft);
      }
      board(s, CF.at(8.6, 0, -2).mul(CF.rot(0, 14, 0)), 4.6, 1.7, 3.6, 'BOING!', { color: '#ff8a3d', solid: false });
    });
  }, 'Shops');
  group('InfoCorner', (s) => {
    s.within(spot(7, 57), () => {
      board(s, CF.at(0, 0, 0), 13, 8.2, 6.2, 'HOW TO PLAY', { color: '#4cbf5a', name: 'HowTo', gui: { kind: 'howto' } });
      s.box([0, 11.0, 0.2], [15, 0.6, 2.6], '#ff5fa2', { rot: [0, 0, 0], solid: false });
      s.wedge([0, 11.8, 0.85], [15, 1.4, 1.4], '#ff5fa2', soft);
      s.wedge([0, 11.8, -0.45], [15, 1.4, 1.4], '#ff5fa2', { ...soft, rot: [0, 180, 0] });
      both((k) => { bush(s, [8.8 * k, 0, 0.6], 0.8, '#4fb040', '#ff5fa2'); });
      s.within(CF.at(-10, 0, -5).mul(CF.rot(0, -35, 0)), () => bench(s));
      s.within(CF.at(10, 0, -5).mul(CF.rot(0, 35, 0)), () => bench(s));
    });
  }, 'Shops');

  function bench(s) {
    s.box([0, 1.5, 0], [5.2, 0.36, 1.7], '#ffb55e');
    s.box([0, 2.7, 0.85], [5.2, 1.2, 0.3], '#ffb55e', { rot: [-8, 0, 0], solid: false });
    both((k) => s.box([2.0 * k, 0.7, 0.1], [0.5, 1.4, 1.5], '#8a4dff', soft));
  }

  // ───────────────────────────────────────────────────────── sign posts
  group('Signs', (s) => {
    const post = (a, r, list) => s.within(facing(r, a), () => {
      s.cyl([0, 0.5, 0], 1.8, 0.8, '#8a5529');
      s.cyl([0, 6.4, 0], 0.7, 12.4, '#a8703c');
      s.ball([0, 12.9, 0], 1.3, '#ffc933', soft);
      list.forEach(([text, col, dir, y]) => {
        s.box([1.6 * dir, y, -0.45], [5.6, 1.5, 0.4], col, { ...soft, name: 'Arrow', gui: { text, faces: ['Front', 'Back'] } });
        s.tri(CF.at(4.4 * dir, y, -0.45).mul(CF.rot(0, 0, -90 * dir)), 2.2, 1.4, 0.4, col, soft);
      });
    });
    post(12, 60.2, [['UPGRADES', '#3da9ff', 1, 11.4], ['CONVEYOR', '#ff5fa2', -1, 9.6]]);
    post(78, 60.2, [['BOOSTS', '#ff5fa2', 1, 11.4], ['CONVEYOR', '#8a4dff', -1, 9.6]]);
    post(146, 60.2, [['COLLECTION', '#8a4dff', 1, 11.4], ['FOUNTAIN', '#3da9ff', -1, 9.6]]);
    post(192, 60.2, [['REBIRTH', '#ff9d2e', 1, 11.4], ['CONVEYOR', '#ff5fa2', -1, 9.6]]);
    post(282, 60.2, [['BOING!', '#ff8a3d', -1, 11.4], ['HOW TO PLAY', '#4cbf5a', 1, 9.6]]);
  });

  // ───────────────────────────────────────────────────────── lamps + bunting around the plaza
  group('Lamps', (s) => {
    const L = [];
    for (let i = 0; i < 8; i++) [-9.2, 9.2].forEach((d) => L.push(i * 45 + d));
    L.forEach((a, i) => lamp(s, facing(61.6, a), i % 4 < 2 ? '#8a4dff' : '#ff5fa2'));
    // coloured flags hang across each gate path
    for (let i = 0; i < 8; i++) {
      const [p, q] = [polar(61.6, i * 45 - 9.2, 11.6), polar(61.6, i * 45 + 9.2, 11.6)];
      const n = 8;
      let prev = p;
      for (let j = 1; j <= n; j++) {
        const t = j / n;
        const cur = [p[0] + (q[0] - p[0]) * t, 11.6 - Math.sin(t * Math.PI) * 0.7, p[2] + (q[2] - p[2]) * t];
        s.seg(prev, cur, 0.12, '#ffffff', tiny);
        const mid = [(prev[0] + cur[0]) / 2, (prev[1] + cur[1]) / 2 - 0.62, (prev[2] + cur[2]) / 2];
        s.add('block', [1.05, 1.05, 0.12], CF.look(mid, [0, mid[1], 0]).mul(CF.rot(0, 0, 45)), ['#ff5a6e', '#ffd23f', '#4cd964', '#3da9ff', '#ff7ad0', '#8a4dff'][j % 6], tiny);
        prev = cur;
      }
    }
  });

  // ───────────────────────────────────────────────────────── trees, bushes, flowers, hills
  group('Trees', (s) => {
    const kinds = ['round', 'blossom', 'apple', 'pine', 'round', 'candy', 'round', 'palm'];
    for (let i = 0; i < 8; i++) {
      const a = gap(i);
      const put = (r, off, kind, k) => tree(s, kind, facing(r, a).mul(CF.at(off, 0, 0)).mul(CF.rot(0, R.range(0, 360), 0)), k);
      put(80, R.range(-1.5, 1.5), kinds[i], 0.95);
      put(95, -7.5, kinds[(i + 2) % 8], 1.1);
      put(97, 7.5, kinds[(i + 5) % 8], 1.0);
      put(113, 0, kinds[(i + 1) % 8], 1.35);
      put(118, -16, 'pine', 1.2);
      put(119, 16, 'round', 1.25);
      put(134, 7, kinds[(i + 3) % 8], 1.3);
      put(136, -9, 'pine', 1.45);
    }
    for (let i = 0; i < 26; i++) {
      const a = i * 13.85 + 4;
      tree(s, ['pine', 'round', 'pine', 'blossom'][i % 4], facing(R.range(146, 156), a).mul(CF.rot(0, i * 50, 0)), R.range(1.35, 1.75));
    }
  });
  group('Bushes', (s) => {
    for (let i = 0; i < 8; i++) {
      const a = gap(i);
      [[69, -3.6, 0.9], [69.5, 3.8, 0.8], [75, 0, 1.05], [87, 4, 1.1], [88, -4.5, 1.0], [104, 10, 1.3], [105, -9, 1.2], [126, 1, 1.5]].forEach(([r, o, k], j) => {
        const p = facing(r, a).mul(CF.at(o, 0, 0)).p;
        bush(s, p, k, ['#4fb040', '#5cc24a', '#3fa24a'][j % 3], j % 3 === 0 ? ['#ff5fa2', '#ffd23f', '#7cf3ff', '#ff8a3d'][i % 4] : null);
      });
      rock(s, facing(83, a).mul(CF.at(-6, 0, 0)).p, 0.8);
      rock(s, facing(109, a).mul(CF.at(13, 0, 0)).p, 1.3);
    }
  });
  group('Flowers', (s) => {
    const cols = ['#ff7ad0', '#ffffff', '#ffb020', '#8f7bff', '#ff5a6e', '#7cd8ff'];
    for (let i = 0; i < 8; i++) {
      const a = gap(i);
      for (let j = 0; j < 9; j++) {
        const r = R.range(68, 124), w = Math.max(3, 0.383 * r - 27);
        const p = facing(r, a).mul(CF.at(R.range(-w, w), 0, 0)).p;
        flower(s, p, cols[(i + j) % cols.length], R.range(1.0, 1.5));
      }
      for (let j = 0; j < 7; j++) {
        const r = R.range(67, 130), w = Math.max(3, 0.383 * r - 27);
        tuft(s, facing(r, a).mul(CF.at(R.range(-w, w), 0, 0)).p, R.range(1.1, 1.8));
      }
    }
  });
  group('Hills', (s) => {
    for (let i = 0; i < 18; i++) {
      const a = i * 20 + R.range(-4, 4), r = R.range(168, 178);
      const p = polar(r, a, -3);
      const h = R.range(26, 54);
      s.ell(p, [R.range(52, 74), h, R.range(46, 58)], ['#63c447', '#58b53f', '#6fd052'][i % 3], { rot: [0, -a, 0], solid: false });
      if (i % 3 === 0) s.ell([p[0] * 0.965, p[1] + 1, p[2] * 0.965], [30, h * 0.6, 26], '#7cda5c', { rot: [0, -a, 0], solid: false });
    }
  });
  group('Clouds', (s) => {
    for (let i = 0; i < 13; i++) {
      s.within(facing(R.range(150, 330), i * 27.7 + R.range(-6, 6), true, R.range(78, 132)), () => cloud(s, [0, 0, 0], R.range(1.2, 2.5)));
    }
  });
  [[118, 62, 66, '#ff5a6e', '#ffffff'], [132, 190, 78, '#3da9ff', '#ffd23f'], [126, 310, 58, '#8a4dff', '#ff9fce']].forEach(([r, a, y, c1, c2], i) => {
    anim('Balloon' + (i + 1), CF.at(...polar(r, a, y)), { Bob: 3.2, BobSpeed: 0.5 + i * 0.09, SpinY: 5 }, (s) => {
      s.ell([0, 8, 0], [17, 19, 17], c1);
      [0, 60, 120].forEach((q) => s.ell([0, 8, 0], [17.3, 19.2, 4.4], c2, { rot: [0, q, 0] }));
      s.cyl([0, -1.2, 0], 5.2, 0.9, '#ffc933');
      s.box([0, -7.2, 0], [4.6, 3.4, 4.6], '#b9793f');
      s.box([0, -5.4, 0], [5.2, 0.6, 5.2], '#8a5529');
      [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(([x, z]) => s.seg([x * 2.1, -5.4, z * 2.1], [x * 2.1, -1.2, z * 2.1], 0.2, '#ffffff'));
      s.ball([0, -4.6, 0], 2.3, '#ffe14d');
      both((k) => s.ell([0.45 * k, -4.3, -1.05], [0.42, 0.55, 0.2], '#1b1230'));
    });
  });

  // ───────────────────────────────────────────────────────── invisible world border
  group('Boundary', (s) => {
    for (let i = 0; i < 32; i++) s.box(facing(158, (i / 32) * 360).move(0, 60, 0), [32, 130, 2], '#ffffff', { transparency: 1, noShadow: true, name: 'Wall', query: false });
  });

  return { groups, animated, belt: belt.parts, screens };
}
