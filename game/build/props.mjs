// Additional 3D assets built with the same cartoon Shapes library:
// - 6 Food Rain items (Pizza, Donut, Burger, Apple, Icecream, Cheese)
// - EventRainbow sky arch
// - GuideArrow & GuideChevron navigation helpers
// - SqueakyHammer tool geometry
// - Professor Goop (Rival NPC)
// - Base Shield energy barrier walls
import { Shapes } from './lib/shapes.mjs';
import { CF } from './lib/cframe.mjs';

const both = (fn) => { fn(-1); fn(1); };
const soft = { solid: false, query: false };
const tiny = { solid: false, query: false, noShadow: true };

export function buildProps() {
  const make = (fn) => {
    const s = new Shapes();
    fn(s);
    return s.parts;
  };

  // ───────────────────────────────────────────────────────── 6 Food Rain models
  const foods = {
    Pizza: make((s) => {
      s.tri(CF.at(0, 0, 0.9).mul(CF.rot(-90, 0, 0)), 2.8, 3.2, 0.28, '#ffd25a', soft);
      s.box([0, 0.16, 1.05], [2.95, 0.44, 0.52], '#d98a36', soft);
      [[-0.45, 0.3], [0.42, 0.45], [0, -0.45], [-0.22, -1.1]].forEach(([x, z]) =>
        s.cyl([x, 0.2, z], 0.56, 0.12, '#e0314b', tiny));
      s.ell([0.25, 0.24, -0.1], [0.34, 0.1, 0.22], '#4cd964', tiny);
    }),
    Donut: make((s) => {
      const c = CF.rot(90, 0, 0);
      for (let i = 0; i < 12; i++) {
        const a = i * 30;
        s.add('ell', [0.95, 0.72, 0.72], c.mul(CF.rot(0, 0, a)).mul(CF.at(0, 0.92, 0)), '#e0a258', soft);
        s.add('ell', [0.92, 0.66, 0.5], c.mul(CF.rot(0, 0, a)).mul(CF.at(0, 0.92, -0.18)), '#ff6fb5', soft);
      }
      for (let i = 0; i < 8; i++) {
        const a = (i * 45 * Math.PI) / 180;
        s.ell([Math.cos(a) * 0.92, 0.46, Math.sin(a) * 0.92], [0.14, 0.1, 0.32], ['#ffe14d', '#7cf3ff', '#ffffff', '#7dff8a'][i % 4], { ...tiny, rot: [0, i * 37, 0] });
      }
    }),
    Burger: make((s) => {
      s.cyl([0, -0.48, 0], 2.5, 0.42, '#d98a36', soft);
      s.cyl([0, -0.12, 0], 2.55, 0.38, '#6b3a1e', soft);
      s.box([0, 0.1, 0], [2.25, 0.12, 2.25], '#ffc933', { ...tiny, rot: [0, 22, 0] });
      s.cyl([0, 0.22, 0], 2.65, 0.16, '#58cf52', tiny);
      s.cyl([0, 0.34, 0], 2.2, 0.14, '#ff4757', tiny);
      s.ell([0, 0.68, 0], [2.55, 1.05, 2.55], '#e69b45', soft);
      [[-0.4, 0.2], [0.42, 0.25], [0, -0.45], [-0.25, -0.2], [0.3, -0.3]].forEach(([x, z]) =>
        s.ell([x, 1.16, z], [0.14, 0.08, 0.24], '#fff3cf', tiny));
    }),
    Apple: make((s) => {
      s.ell([0, 0.1, 0], [2.2, 2.15, 2.2], '#ff3b4e', soft);
      both((k) => s.ell([0.42 * k, 0.25, 0], [1.45, 2.05, 1.9], '#ff3b4e', soft));
      s.ell([-0.45, 0.55, -0.78], [0.45, 0.65, 0.16], '#ff9aa6', { ...tiny, rot: [-18, 22, 16] });
      s.seg([0, 0.95, 0], [0.22, 1.55, 0], 0.2, '#6b4423', soft);
      s.ell([0.58, 1.42, 0], [0.85, 0.16, 0.45], '#58cf52', { ...tiny, rot: [0, 0, -18] });
    }),
    Icecream: make((s) => {
      [[0.45, -1.15], [0.75, -0.75], [1.05, -0.35], [1.35, 0.05]].forEach(([d, y], i) =>
        s.cyl([0, y, 0], d, 0.44, i % 2 ? '#e0a258' : '#cf8e42', soft));
      s.ball([0, 0.68, 0], 1.75, '#ff8fd0', soft);
      s.ball([0, 1.58, 0], 1.35, '#fff6dc', soft);
      s.ball([0, 2.25, 0], 0.52, '#ff2f52', tiny);
    }),
    Cheese: make((s) => {
      s.wedge([0, 0, 0], [2.2, 1.4, 2.6], '#ffd43b', { ...soft, rot: [0, 90, 0] });
      [[-0.5, 0.2, -0.6, 0.48], [0.4, -0.1, 0.5, 0.42], [0.2, 0.35, -0.3, 0.34], [-0.8, -0.2, 0.3, 0.38]].forEach(([x, y, z, d]) =>
        s.ball([x, y, z], d, '#e6a817', tiny));
    }),
  };

  // ───────────────────────────────────────────────────────── Rainbow Hour arch
  const eventRainbow = make((s) => {
    const bands = ['#ff4d6d', '#ff9f1c', '#ffe14d', '#4ade80', '#38bdf8', '#6366f1', '#c084fc'];
    const N = 26;
    bands.forEach((col, b) => {
      const R = 96 - b * 2.4;
      for (let i = 0; i < N; i++) {
        const a0 = ((i + 0.5) / N) * Math.PI;
        const x = Math.cos(a0) * R;
        const y = Math.sin(a0) * R * 0.78 + 4;
        const tangent = Math.atan2(Math.cos(a0) * 0.78, -Math.sin(a0)) * (180 / Math.PI);
        s.box(CF.at(x, y, 0).mul(CF.rot(0, 28, tangent)), [((Math.PI * R) / N) * 1.06, 2.25, 2.8], col, {
          ...tiny,
          material: 'Neon',
          transparency: 0.22,
        });
      }
    });
    both((k) => {
      [[0, 0, 0, 14], [5, -1, 3, 10], [-5, -1, -2, 10], [0, 3, 1, 9]].forEach(([dx, dy, dz, d]) => {
        const base = CF.rot(0, 28, 0).point([90 * k + dx, 4 + dy, dz]);
        s.ell(base, [d * 1.3, d * 0.85, d], '#ffffff', tiny);
      });
    });
  });

  // ───────────────────────────────────────────────────────── Guide arrow & chevron
  const guideArrow = make((s) => {
    s.cyl([0, 1.35, 0], 0.95, 1.9, '#ffe14d', { ...tiny, material: 'Neon' });
    s.tri([0, -0.9, 0], 2.5, 1.6, 0.9, '#ffe14d', { ...tiny, material: 'Neon', rot: [0, 0, 180] });
    s.tri([0, -0.9, 0], 2.5, 1.6, 0.9, '#ffe14d', { ...tiny, material: 'Neon', rot: [0, 90, 180] });
    s.torus = null;
    s.cyl([0, 2.45, 0], 1.25, 0.35, '#ffffff', { ...tiny, material: 'Neon' });
  });

  const guideChevron = make((s) => {
    // CFrame.lookAt points -Z towards the goal
    both((k) => {
      s.box(CF.at(0.58 * k, 0.1, 0).mul(CF.rot(0, -38 * k, 0)), [0.46, 0.14, 1.65], '#ffe14d', {
        ...tiny,
        material: 'Neon',
        transparency: 0.15,
      });
    });
  });

  // ───────────────────────────────────────────────────────── SqueakyHammer tool
  const hammer = make((s) => {
    // Handle is centred at [0, 0, 0] (vertical stick along Y)
    s.cyl([0, 0, 0], 0.42, 3.2, '#ffb55e', { name: 'Handle' });
    s.cyl([0, -1.35, 0], 0.56, 0.45, '#8a4dff');
    s.ball([0, -1.65, 0], 0.65, '#ffc933');
    s.cyl([0, 1.1, 0], 0.62, 0.4, '#ffc933');
    // Big soft squeaky mallet head along Z (front/back swing)
    s.disc([0, 1.65, 0], 1.85, 2.7, '#ff4d6d');
    s.disc([0, 1.65, 0], 1.95, 0.9, '#ffffff');
    both((k) => {
      s.disc([0, 1.65, 1.38 * k], 1.98, 0.28, '#ffe14d');
      s.ell([0, 1.65, 1.54 * k], [1.5, 1.5, 0.32], '#ff8fab');
    });
    both((k) => s.star(CF.at(0.96 * k, 1.65, 0).mul(CF.rot(0, 90 * k, 0)), 0.42, 0.16, '#ffe14d'));
  });

  // ───────────────────────────────────────────────────────── Professor Goop (Rival NPC)
  const rival = make((s) => {
    const G = '#6ee787', COAT = '#ffffff';
    // Shoes & coat hem
    both((k) => {
      s.ell([0.75 * k, 0.32, -0.25], [1.0, 0.62, 1.45], '#3a2a63');
      s.cyl([0.72 * k, 0.95, 0], 0.72, 1.1, '#4b3b78');
    });
    s.cyl([0, 2.35, 0], 3.1, 2.5, COAT);
    s.box([0, 2.35, -1.48], [0.75, 2.45, 0.24], '#7c4dff', soft);
    // Bow tie
    both((k) => s.tri(CF.at(0.38 * k, 3.42, -1.58).mul(CF.rot(0, 0, 90 * k)), 0.52, 0.58, 0.22, '#ff4d6d', soft));
    s.ball([0, 3.42, -1.62], 0.32, '#ffc933', soft);
    // Gooey green professor head
    const E = { c: [0, 4.65, 0], r: [1.55, 1.45, 1.48] };
    s.ell(E.c, [3.1, 2.9, 2.96], G);
    // Wild slime hair tufts + round spectacles
    [[-0.6, 6.15, 18], [0, 6.3, 0], [0.65, 6.1, -20]].forEach(([x, y, r]) =>
      s.ell([x, y, 0], [0.55, 0.95, 0.55], '#45c466', { ...soft, rot: [0, 0, r] }));
    s.eyes(E, 24, 12, 0.48, { skin: G, iris: '#3b82f6', blink: false });
    both((k) => {
      const gcf = s.on(E, 24 * k, 12, 0.22);
      s.disc(gcf, 1.18, 0.1, '#bfe9ff', { ...tiny, transparency: 0.55 });
      s.cyl(gcf.turn(90, 0, 0), 1.26, 0.14, '#2a1a52', tiny);
    });
    s.seg(s.on(E, -8, 13, 0.25).p, s.on(E, 8, 13, 0.25).p, 0.12, '#2a1a52', tiny);
    s.smile(E, 0, -14, 22, 9, 0.14, '#1b4d2e');
    // Arms + clipboard
    both((k) => {
      s.limb([1.55 * k, 3.1, 0], [2.15 * k, 2.15, -0.65], 0.58, COAT, { tip: 1.05, tipColor: G });
    });
    s.box([-2.2, 2.25, -1.15], [1.15, 1.5, 0.16], '#c98a4b', { ...soft, rot: [-28, 18, 12] });
    s.box([-2.2, 2.28, -1.23], [0.92, 1.2, 0.1], '#ffffff', { ...tiny, rot: [-28, 18, 12] });
  });

  // ───────────────────────────────────────────────────────── Base Shield energy walls (base-local)
  const shieldWalls = make((s) => {
    const C = '#59d8ff';
    const opt = { ...tiny, material: 'ForceField', transparency: 1, name: 'Wall' };
    // Front gate energy curtain + perimeter energy walls
    s.box([0, 5.4, -22], [12.4, 9.8, 0.45], C, { ...opt, material: 'Neon' });
    both((k) => s.box([15.6 * k, 5.8, -22], [12.6, 4.6, 0.35], C, opt));
    both((k) => s.box([22 * k, 5.8, 0], [0.35, 4.6, 44], C, opt));
    s.box([0, 5.8, 22], [44, 4.6, 0.35], C, opt);
  });

  return { foods, eventRainbow, guideArrow, guideChevron, hammer, rival, shieldWalls };
}
