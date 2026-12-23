// Eight themed player bases plus the upgrade sets that are physically added when a base grows.
// Local frame of a base: origin = floor centre, front gate at z = -22 looking at the plaza (-Z).
import { Shapes } from './lib/shapes.mjs';
import { CF, light, dark, mix, v } from './lib/cframe.mjs';
import { facing, bush, flower } from './map.mjs';

export const BASE_RADIUS = 88;
export const HALF = 22;
const FACADE_SCALE = 1.38;
const soft = { solid: false };
const tiny = { solid: false, noShadow: true };
const both = (fn) => { fn(-1); fn(1); };

export const THEMES = [
  { id: 'Berry', name: 'Berry Burrow', main: '#ff5a7a', light: '#ffd6de', dark: '#c42a4d', accent: '#57c84d', floor: '#ffeef1' },
  { id: 'Citrus', name: 'Citrus Court', main: '#ff9b2f', light: '#ffe3ba', dark: '#d96a0b', accent: '#7ccf3a', floor: '#fff5e2' },
  { id: 'Honey', name: 'Honey Hive', main: '#ffc928', light: '#fff0b5', dark: '#b87a10', accent: '#6b4423', floor: '#fffadf' },
  { id: 'Leaf', name: 'Leafy Lodge', main: '#5ecb4f', light: '#d5f6c8', dark: '#2f8f3a', accent: '#a86a35', floor: '#effce8' },
  { id: 'Lagoon', name: 'Bubble Bay', main: '#2fd0c8', light: '#c9f7f3', dark: '#14908f', accent: '#ff8f70', floor: '#e9fcfa' },
  { id: 'Frost', name: 'Frosty Fort', main: '#5db4ff', light: '#d8edff', dark: '#2b73c9', accent: '#ffffff', floor: '#f1f8ff' },
  { id: 'Magic', name: 'Magic Manor', main: '#9a62ff', light: '#e5d8ff', dark: '#5a2bc0', accent: '#ffd23f', floor: '#f6efff' },
  { id: 'Candy', name: 'Candy Castle', main: '#ff7ad0', light: '#ffdcf3', dark: '#c93a97', accent: '#7fe3ff', floor: '#fff2fb' },
];

/** Creature slots in base-local space; `level` = base level that unlocks the slot. */
export const PADS = [
  [-9, 0.66, -9, 1], [9, 0.66, -9, 1], [-17, 0.66, -9, 1], [17, 0.66, -9, 1], [-9, 0.66, -0.5, 1], [9, 0.66, -0.5, 1],
  [-17, 0.66, -0.5, 2], [17, 0.66, -0.5, 2],
  [-9, 5.2, 8.5, 3], [9, 5.2, 8.5, 3], [-17, 5.2, 8.5, 3], [17, 5.2, 8.5, 3],
  [-17, 0.66, -17.4, 4], [17, 0.66, -17.4, 4],
  [-8.6, 10.4, 17.5, 5], [8.6, 10.4, 17.5, 5], [-17, 10.4, 17.5, 5], [17, 10.4, 17.5, 5],
  [-4.6, 15.6, 25.7, 6], [4.6, 15.6, 25.7, 6],
].map(([x, y, z, level]) => ({ pos: [x, y + 0.6, z], floor: y, level }));

const T = (tint, o = {}) => ({ tint, ...o });

function pad(s, p, gold) {
  const [x, , z] = p.pos, y = p.floor;
  s.cyl([x, y + 0.15, z], 7.3, 0.3, '#888888', T('dark'));
  s.cyl([x, y + 0.32, z], 6.9, 0.2, '#ffffff', { ...T(gold ? null : 'accent'), color: gold ? '#ffd23f' : '#ffffff', material: 'Neon', solid: false, noShadow: true });
  s.cyl([x, y + 0.45, z], 6.3, 0.3, '#ffffff', gold ? { color: '#fff0b8' } : T('light'));
}

function stairs(s, z0, z1, y0, y1, w) {
  const n = Math.round((y1 - y0) / 0.87);
  for (let i = 0; i < n; i++) {
    const top = y0 + ((y1 - y0) * (i + 1)) / n;
    const zc = z0 + ((z1 - z0) * (i + 0.5)) / n;
    s.box([0, (y0 + top) / 2, (zc + z1) / 2 - 0.0], [w, top - y0, z1 - zc + (z1 - z0) / n / 2], '#ffffff', T(i % 2 ? 'light' : 'floor'));
  }
  both((k) => s.box([k * (w / 2 + 0.35), (y0 + y1) / 2 + 0.2, (z0 + z1) / 2], [0.7, 0.8, Math.hypot(z1 - z0, y1 - y0) + 0.4], '#ffffff', { ...T('main'), rot: [(-Math.atan2(y1 - y0, z1 - z0) * 180) / Math.PI, 0, 0], solid: false }));
}
function railing(s, z, y, gapHalf, xMax) {
  both((k) => {
    const x0 = gapHalf + 0.6, L = xMax - x0;
    s.box([k * (x0 + L / 2), y + 1.7, z], [L, 0.36, 0.5], '#ffffff', { ...T('main'), solid: false });
    const n = Math.max(2, Math.round(L / 4.2));
    for (let i = 0; i <= n; i++) {
      s.cyl([k * (x0 + (L * i) / n), y + 0.85, z], 0.5, 1.7, '#ffffff', { ...T('light'), solid: false });
      s.ball([k * (x0 + (L * i) / n), y + 2.05, z], 0.8, '#ffffff', { ...T('accent'), solid: false });
    }
  });
}

/** Upgrade sets shared by all bases: colours are "tints" resolved to the owner's theme in game. */
export function buildLevels() {
  const sets = {};
  const set = (name, fn) => {
    const s = new Shapes();
    fn(s);
    sets[name] = s.parts;
  };
  const padsOf = (s, level) => PADS.filter((p) => p.level === level).forEach((p) => pad(s, p, level === 6));

  set('Base1', (s) => padsOf(s, 1));
  set('Base2', (s) => {
    padsOf(s, 2);
    // lanterns on the inner corners and glowing carpet edges
    [[-20.4, -13.4], [20.4, -13.4], [-13, 3.0], [13, 3.0]].forEach(([x, z]) => {
      s.cyl([x, 2.6, z], 0.5, 4.2, '#ffffff', { ...T('dark'), solid: false });
      s.ball([x, 5.3, z], 1.5, '#fff2b0', { material: 'Neon', solid: false, light: { color: '#ffe9a8', range: 12, brightness: 0.8 } });
      s.ell([x, 6.1, z], [1.2, 0.5, 1.2], '#ffc933', soft);
    });
    both((k) => s.box([3.75 * k, 0.72, -10.5], [0.3, 0.14, 22], '#ffffff', { ...T('accent'), material: 'Neon', ...tiny }));
  });
  set('Base3', (s) => {
    s.box([0, 2.9, 8.5], [43, 4.6, 9], '#ffffff', T('light'));
    s.box([0, 5.04, 8.5], [43.4, 0.36, 9.4], '#ffffff', T('main'));
    s.box([0, 5.1, 8.6], [42, 0.32, 8.6], '#ffffff', T('floor'));
    for (let i = 0; i < 5; i++) both((k) => {
      s.box([k * (5.8 + i * 3.7), 2.6, 3.92], [2.5, 2.7, 0.24], '#ffffff', { ...T(i % 2 ? 'accent' : 'main'), solid: false });
      s.disc([k * (5.8 + i * 3.7), 3.95, 3.92], 2.5, 0.24, '#ffffff', { ...T(i % 2 ? 'accent' : 'main'), solid: false });
    });
    stairs(s, -1.8, 4.0, 0.66, 5.2, 6.8);
    railing(s, 4.5, 5.2, 3.8, 21.2);
    padsOf(s, 3);
  });
  set('Base4', (s) => {
    padsOf(s, 4);
    // proper gate towers
    both((k) => {
      s.cyl([k * 11.6, 5.2, -22], 4.2, 9.2, '#ffffff', T('light'));
      s.cyl([k * 11.6, 0.9, -22], 5.0, 1.0, '#ffffff', T('dark'));
      s.cyl([k * 11.6, 6.2, -22], 4.5, 0.7, '#ffffff', { ...T('main'), solid: false });
      s.cyl([k * 11.6, 10.1, -22], 5.2, 1.0, '#ffffff', { ...T('main'), solid: false });
      [0, 60, 120, 180, 240, 300].forEach((a) => s.box(CF.at(k * 11.6, 11.1, -22).mul(CF.rot(0, a, 0)).mul(CF.at(0, 0, -2.1)), [1.2, 1.2, 0.8], '#ffffff', { ...T('light'), solid: false }));
      s.cyl([k * 11.6, 13.4, -22], 0.36, 6.4, '#ffffff', soft);
      s.wedge(CF.at(k * 11.6 + k * 1.7, 15.5, -22).mul(CF.rot(0, k * 90, 0)), [0.24, 1.9, 3.2], '#ffffff', { ...T('main'), solid: false });
      s.ball([k * 11.6, 16.8, -22], 0.9, '#ffc933', soft);
      s.disc([k * 11.6, 7.9, -24.0], 1.9, 0.5, '#fff2b0', { material: 'Neon', solid: false });
    });
  });
  set('Base5', (s) => {
    s.box([0, 5.5, 17.5], [43, 9.8, 9], '#ffffff', T('light'));
    s.box([0, 10.24, 17.5], [43.4, 0.36, 9.4], '#ffffff', T('main'));
    s.box([0, 10.3, 17.6], [42, 0.32, 8.6], '#ffffff', T('floor'));
    stairs(s, 7.4, 13.0, 5.2, 10.4, 6.8);
    railing(s, 13.5, 10.4, 3.8, 21.2);
    both((k) => [7.4, 13, 18.6].forEach((x, i) => {
      s.box([k * x, 8.0, 12.84], [3.2, 4.2, 0.2], '#ffffff', { ...T(i % 2 ? 'accent' : 'main'), solid: false });
      s.tri([k * x, 5.9, 12.84], 3.2, 1.5, 0.2, '#ffffff', { ...T(i % 2 ? 'accent' : 'main'), rot: [0, 0, 180], solid: false });
      s.star([k * x, 8.2, 12.66], 0.62, 0.24, '#ffe9a8', { material: 'Neon', solid: false });
    }));
    padsOf(s, 5);
  });
  set('Base6', (s) => {
    s.box([0, 15.0, 25.8], [19.6, 1.2, 8.4], '#ffffff', T('main'));
    s.box([0, 15.5, 25.8], [18.6, 0.36, 7.8], '#ffffff', T('floor'));
    both((k) => {
      s.cyl([k * 8.2, 7.5, 28.2], 1.8, 14, '#ffffff', T('light'));
      s.cyl([k * 8.2, 13.9, 28.2], 2.6, 0.9, '#ffc933', soft);
      s.cyl([k * 9.3, 16.9, 22.2], 0.6, 2.7, '#ffc933', soft);
      s.ball([k * 9.3, 18.6, 22.2], 1.3, '#fff2b0', { material: 'Neon', solid: false });
      // celebration spotlights
      s.cyl([k * 19.5, 11.0, 20.6], 1.6, 1.2, '#ffc933', soft);
      s.seg([k * 19.5, 11.6, 20.6], [k * 25, 44, 26], 1.5, '#fff6cf', { material: 'Neon', transparency: 0.72, ...tiny });
    });
    stairs(s, 16.4, 21.9, 10.4, 15.6, 5.4);
    padsOf(s, 6);
  });

  // Income: a treasure pile that grows between the pads
  const coin = (s, x, y, z, d = 1.5) => {
    s.cyl([x, y, z], d, 0.32, '#ffc222', { ...soft, reflectance: 0.12 });
    s.cyl([x, y + 0.03, z], d * 0.7, 0.32, '#ffe27a', { ...tiny, reflectance: 0.12 });
  };
  const spots = [[-13, -4.8], [13, -4.8], [-13, -13.3], [13, -13.3]];
  const stack = (s, [x, z], n, dx, dz) => { for (let i = 0; i < n; i++) coin(s, x + dx + (i % 2) * 0.08, 0.86 + i * 0.33, z + dz); };
  set('Income1', (s) => stack(s, spots[0], 3, 0, 0));
  set('Income2', (s) => stack(s, spots[1], 3, 0, 0));
  set('Income3', (s) => { stack(s, spots[0], 5, -1.3, 0.5); stack(s, spots[1], 2, 1.3, 0.5); });
  set('Income4', (s) => { stack(s, spots[1], 5, 0.2, -1.4); s.ell([spots[0][0] + 0.9, 1.15, spots[0][1] - 1.2], [0.9, 1.1, 0.9], '#ff4d6d', { ...soft, reflectance: 0.1 }); });
  set('Income5', (s) => { [2, 3].forEach((i) => stack(s, spots[i], 4, 0, 0)); });
  set('Income6', (s) => { [2, 3].forEach((i) => { stack(s, spots[i], 6, 1.3, 0.4); s.ell([spots[i][0] - 1.0, 1.15, spots[i][1] - 1.0], [0.9, 1.1, 0.9], '#3da9ff', { ...soft, reflectance: 0.1 }); }); });
  set('Income7', (s) => { [0, 1].forEach((i) => { const [x, z] = spots[i]; [0, 1, 2].forEach((j) => s.box([x + 0.3, 1.0 + Math.floor(j / 2) * 0.6, z + 1.4 - (j % 2) * 0.8 - Math.floor(j / 2) * 0.4], [1.7, 0.55, 0.7], '#ffc222', { ...soft, reflectance: 0.15 })); }); });
  set('Income8', (s) => { [0, 1, 2, 3].forEach((i) => stack(s, spots[i], 9, 0, 1.45)); });
  set('Income9', (s) => both((k) => {
    // little golden goobers guard the stairs
    s.cyl([4.9 * k, 1.1, -4.8], 1.9, 0.9, '#ffffff', soft);
    s.ell([4.9 * k, 2.6, -4.8], [1.7, 2.3, 1.6], '#ffc222', { ...soft, reflectance: 0.15 });
    both((q) => s.ell([4.9 * k + 0.35 * q, 2.95, -5.52], [0.4, 0.52, 0.2], '#6b4423', tiny));
    s.ball([4.9 * k, 3.9, -4.8], 0.55, '#ff4d6d', soft);
  }));
  set('Income10', (s) => {
    s.disc([0, 18.0, -23], 5.2, 0.8, '#ffc222', { ...soft, reflectance: 0.15 });
    s.disc([0, 18.0, -23], 4.0, 1.0, '#ffe27a', { ...soft, reflectance: 0.15 });
    s.star([0, 18.0, -23], 1.05, 1.3, '#ff9d1e', soft);
    both((k) => s.ell([3.6 * k, 18.2, -23], [2.6, 1.0, 0.4], '#ffffff', { ...soft, rot: [0, 0, 24 * k] }));
  });

  // Shield: generators around the gate and corners
  set('Shield1', (s) => both((k) => {
    s.cyl([k * 9.4, 0.9, -25.2], 2.4, 1.2, '#3a2a63', soft);
    s.cyl([k * 9.4, 1.7, -25.2], 1.7, 0.7, '#5b6b9a', soft);
    s.ell([k * 9.4, 3.4, -25.2], [1.3, 2.9, 1.3], '#59d8ff', { ...soft, material: 'Neon' });
  }));
  set('Shield2', (s) => both((k) => [0, 120, 240].forEach((a) => s.ell(CF.at(k * 9.4, 2.9, -25.2).mul(CF.rot(0, a, 0)).mul(CF.at(0, 0, -1.05)).mul(CF.rot(-16, 0, 0)), [0.42, 1.9, 0.42], '#a9ecff', { ...soft, material: 'Neon' }))));
  set('Shield3', (s) => { both((k) => s.box([k * 22, 4.5, 0], [0.24, 0.24, 43], '#59d8ff', { ...tiny, material: 'Neon' })); both((k) => s.box([k * 15.6, 4.5, -22], [12.6, 0.24, 0.24], '#59d8ff', { ...tiny, material: 'Neon' })); });
  set('Shield4', (s) => [[-22, -22], [22, -22], [-22, 22], [22, 22]].forEach(([x, z]) => {
    s.cyl([x, 4.4, z], 1.5, 7.6, '#3a2a63', soft);
    s.cyl([x, 8.3, z], 2.2, 0.5, '#5b6b9a', soft);
    s.ball([x, 9.8, z], 2.1, '#59d8ff', { ...soft, material: 'Neon', light: { color: '#59d8ff', range: 14, brightness: 1.2 } });
  }));
  set('Shield5', (s) => {
    // one emblem on each side of the sign, the gateway itself stays open
    both((k) => s.within(CF.at(8.9 * k, 13.2, -24.2), () => {
      s.ell([0, 0.3, 0], [3.4, 3.4, 0.6], '#2b73c9', soft);
      s.tri([0, 0.1, 0], 3.3, 2.5, 0.56, '#2b73c9', { ...soft, rot: [0, 0, 180] });
      s.ell([0, 0.35, -0.22], [2.5, 2.5, 0.5], '#59d8ff', { ...soft, material: 'Neon' });
      s.star([0, 0.35, -0.46], 0.58, 0.36, '#ffffff', { ...soft, material: 'Neon' });
    }));
  });

  // Decor: garden and party pieces
  set('Decor1', (s) => both((k) => {
    s.box([k * 24.6, 0.45, -8], [3.0, 0.9, 24], '#a8703c', soft);
    s.box([k * 24.6, 0.86, -8], [2.4, 0.3, 23.4], '#6b4423', soft);
    for (let i = 0; i < 7; i++) flower(s, [k * (24.6 + (i % 2 ? 0.5 : -0.5)), 0.95, -18 + i * 3.4], ['#ff5a7a', '#ffd23f', '#ffffff', '#8f63f2'][i % 4], 1.35);
  }));
  set('Decor2', (s) => both((k) => {
    s.box([k * 19.4, 1.2, -25], [4.0, 2.0, 2.6], '#ffffff', T('main'));
    s.box([k * 19.4, 2.25, -25], [4.4, 0.4, 3.0], '#ffffff', T('light'));
    s.ell([k * 19.4, 4.0, -25], [3.7, 3.7, 3.3], '#5cc24a', soft);
    s.ell([k * 19.4, 6.2, -25], [2.6, 2.6, 2.4], '#74d65f', soft);
    s.ball([k * 19.4, 7.8, -25], 1.0, '#ffffff', { ...T('accent'), solid: false });
    [[-1, 4.4, -26.4], [1, 3.6, -26.4], [0.2, 6.2, -26.0]].forEach(([x, y, z]) => s.ball([k * 19.4 + x, y, z], 0.62, '#ff5a7a', tiny));
  }));
  set('Decor3', (s) => both((k) => {
    [[24.5, 17, 24, '#ff5a7a'], [27.4, 21, 21.6, '#ffd23f'], [25.4, 24.4, 26, '#59d8ff']].forEach(([x, y, z, c]) => {
      s.seg([k * 24.8, 0.4, 23.5], [k * x, y - 2.6, z], 0.12, '#ffffff', tiny);
      s.ell([k * x, y, z], [4.4, 5.2, 4.4], c, { ...soft, reflectance: 0.05 });
      s.ell([k * x - 0.9, y + 1.3, z - 1.75], [0.8, 1.3, 0.3], '#ffffff', { ...tiny, transparency: 0.2 });
      s.ball([k * x, y - 2.7, z], 0.6, c, soft);
    });
  }));
  set('Decor4', (s) => {
    // string of bulbs high above the yard
    [-18, -7, 6].forEach((z, r) => {
      const n = 12;
      for (let i = 0; i <= n; i++) {
        const x = -22 + (44 * i) / n;
        const y = 17.5 - Math.sin((i / n) * Math.PI) * 2.6;
        s.ball([x, y, z], 0.85, ['#ff5a7a', '#ffd23f', '#5fd35a', '#59d8ff', '#ff7ad0'][(i + r) % 5], { ...tiny, material: 'Neon' });
        if (i < n) s.seg([x, y + 0.4, z], [x + 44 / n, 17.9 - Math.sin(((i + 1) / n) * Math.PI) * 2.6, z], 0.1, '#ffffff', tiny);
      }
      both((k) => s.cyl([22 * k, 9, z], 0.55, 17.8, '#ffffff', { ...T('main'), solid: false }));
    });
  });
  set('Decor5', (s) => both((k) => {
    // topiary goobers welcome guests outside of the gate
    s.cyl([k * 13.6, 0.9, -26.2], 4.4, 1.4, '#ffffff', T('main'));
    s.ell([k * 13.6, 3.7, -26.2], [3.6, 4.8, 3.4], '#4fb040', soft);
    const E = { c: [k * 13.6, 3.9, -26.2], r: [1.8, 2.4, 1.7] };
    both((q) => {
      s.ell(s.on(E, 25 * q, 16), [1.05, 1.25, 0.5], '#ffffff', tiny);
      s.ell(s.on(E, 25 * q, 16).move(0, 0, -0.2), [0.5, 0.65, 0.24], '#1b1230', tiny);
      s.ell([k * 13.6 + 1.0 * q, 6.4, -26.2], [0.8, 1.5, 0.8], '#74d65f', { ...soft, rot: [0, 0, -16 * q] });
    });
    s.ell(s.on(E, 0, -8), [1.2, 0.8, 0.4], '#5a1230', tiny);
  }));

  // Rebirth trophies
  set('Rebirth1', (s) => {
    s.opts(soft, () => { s.crown([0, 15.4, -23.4], 1.5, 1.8, { gems: ['#ff4d6d', '#59d8ff'] }); });
    both((k) => { s.cyl([k * 7.4, 12.2, -22], 3.4, 0.6, '#ffc933', { ...soft, reflectance: 0.12 }); s.ball([k * 7.4, 13.3, -22], 1.7, '#fff0a8', { ...soft, material: 'Neon' }); });
  });
  set('Rebirth2', (s) => {
    for (let i = 0; i < 18; i++) {
      const a = (i / 18) * 360;
      s.add('ell', [2.3, 0.5, 0.7], CF.at(0, 24.5, -22).mul(CF.rot(0, a, 0)).mul(CF.at(0, 0, -5.4)), i % 2 ? '#ff7af0' : '#7cf3ff', { material: 'Neon', ...tiny });
    }
  });
  set('Rebirth3', (s) => {
    ['#ff4d6d', '#ffb020', '#4ade80', '#38bdf8', '#a855f7'].forEach((c, j) => {
      const r = 25.5 - j * 1.0, n = 18;
      for (let i = 0; i < n; i++) {
        const a = ((i + 0.5) / n) * 180 - 90;
        s.add('block', [((Math.PI * (r + 0.5)) / n) * 1.04, 1.02, 0.8], CF.at(0, 2, -20.4).mul(CF.rot(0, 0, -a)).mul(CF.at(0, r, 0)), c, { material: 'Neon', transparency: 0.25, ...tiny });
      }
    });
  });
  return sets;
}

// ───────────────────────────────────────────────────────── theme props
function strawberry(s, c, k, seedRows) {
  const E = { c, r: [5 * k, 6.1 * k, 4.4 * k] };
  s.ell(c, [10 * k, 12.2 * k, 8.8 * k], '#ff4a63');
  s.ell([c[0], c[1] - 2.4 * k, c[2]], [7.4 * k, 9.6 * k, 6.6 * k], '#ff4a63', soft);
  seedRows.forEach(([pitch, n], r) => {
    for (let i = 0; i < n; i++) s.ell(s.on(E, -66 + (132 * (i + (r % 2 ? 0.5 : 0))) / (n - (r % 2 ? 0 : 1)), pitch), [0.42 * k, 0.72 * k, 0.24 * k], '#ffe27a', tiny);
  });
  for (let i = 0; i < 7; i++) s.add('ell', [2.0 * k, 0.7 * k, 5.2 * k], CF.at(c[0], c[1] + 5.7 * k, c[2]).mul(CF.rot(0, i * 51.4, 0)).mul(CF.rot(-24, 0, 0)).mul(CF.at(0, 0, -2.4 * k)), i % 2 ? '#57c84d' : '#45b03c', soft);
  s.seg([c[0], c[1] + 5.6 * k, c[2]], [c[0] + 0.9 * k, c[1] + 8.4 * k, c[2]], 0.8 * k, '#3f9e3a', soft);
}
function slice(s, cf, R, th, rind, flesh, pith = '#fff6e0') {
  s.disc(cf, 2 * R, th, rind);
  s.disc(cf, 1.82 * R, th + 0.35, pith, soft);
  for (let i = 0; i < 8; i++) s.add('ell', [R * 0.56, R * 0.78, th + 0.9], cf.mul(CF.rot(0, 0, i * 45 + 22)).mul(CF.at(0, R * 0.47, 0)), flesh, soft);
}
export function bee(s, cf, k = 1) {
  s.within(cf, () => {
    s.ell([0, 0, 0], [3 * k, 2.8 * k, 4 * k], '#ffd23f');
    s.ell([0, 0, 0.2 * k], [3.06 * k, 2.86 * k, 0.8 * k], '#3a2a1a');
    s.ell([0, 0, 1.3 * k], [2.5 * k, 2.35 * k, 0.7 * k], '#3a2a1a');
    both((q) => {
      s.ell([1.5 * q * k, 1.7 * k, 0.4 * k], [2.4 * k, 0.24 * k, 1.5 * k], '#e8fbff', { rot: [0, 0, 28 * q], transparency: 0.2 });
      s.ell([0.62 * q * k, 0.4 * k, -1.68 * k], [0.72 * k, 0.9 * k, 0.4 * k], '#1b1230');
      s.ball([0.52 * q * k, 0.6 * k, -1.86 * k], 0.26 * k, '#ffffff');
      s.seg([0.4 * q * k, 1.1 * k, -1.3 * k], [0.8 * q * k, 2.0 * k, -1.8 * k], 0.14 * k, '#3a2a1a');
      s.ell([1.1 * q * k, -0.2 * k, -1.5 * k], [0.55 * k, 0.4 * k, 0.24 * k], '#ff9f7a');
    });
  });
}
function crystal(s, p, h, w, tilt, col, neon) {
  const cf = CF.at(...p).mul(CF.rot(tilt[0], 45, tilt[1]));
  s.box(cf.move(0, h * 0.38, 0), [w, h * 0.76, w], col, { solid: false, material: neon ? 'Neon' : 'SmoothPlastic', transparency: neon ? 0.05 : 0.12 });
  s.box(cf.move(0, h * 0.84, 0), [w * 0.62, h * 0.3, w * 0.62], light(col, 0.35), { solid: false, material: neon ? 'Neon' : 'SmoothPlastic', transparency: neon ? 0.05 : 0.12 });
}
function lollipop(s, p, h, d, cols) {
  s.cyl([p[0], p[1] + h / 2, p[2]], 0.6, h, '#ffffff', soft);
  cols.forEach((c, i) => s.disc([p[0], p[1] + h + d * 0.4, p[2]], d * (1 - i * 0.24), 1.1 + i * 0.2, c, soft));
}
function stripes(s, a, b, d, c1, c2, n, o = {}) {
  for (let i = 0; i < n; i++) s.seg(v.lerp(a, b, i / n), v.lerp(a, b, (i + 1) / n), d, i % 2 ? c2 : c1, o);
}
function door(s, cf, w, h, col, frame) {
  s.within(cf, () => {
    s.box([0, h * 0.42, 0.2], [w + 1.1, h * 0.84, 0.9], frame, soft);
    s.disc([0, h * 0.84, 0.2], w + 1.1, 0.9, frame, soft);
    s.box([0, h * 0.42, 0], [w, h * 0.84, 0.9], col, soft);
    s.disc([0, h * 0.84, 0], w, 0.9, col, soft);
    s.disc([0, h * 0.9, -0.4], w * 0.42, 0.3, '#ffe9a8', { ...tiny, material: 'Neon' });
    s.ball([w * 0.32, h * 0.4, -0.6], 0.6, '#ffc933', tiny);
  });
}
function windowRound(s, cf, d, glow = '#ffeaa0', frame = '#ffffff') {
  s.disc(cf.move(0, 0, 0.1), d * 1.28, 0.8, frame, soft);
  s.disc(cf, d, 0.9, glow, { ...tiny, material: 'Neon' });
  s.box(cf, [d, 0.3, 1.1], frame, tiny);
  s.box(cf, [0.3, d, 1.1], frame, tiny);
}

const FACADE = {
  Berry(s) {
    s.ell([0, 0, 0], [46, 4.5, 15], '#6ccb49', soft);
    strawberry(s, [0, 13.6, 0], 2.15, [[48, 4], [26, 5], [4, 6], [-18, 5], [-38, 4]]);
    door(s, CF.at(0, 0.5, -9.4), 5.4, 7.6, '#a8602c', '#ffffff');
    const E = { c: [0, 13.6, 0], r: [10.75, 13.1, 9.46] };
    both((k) => windowRound(s, s.on(E, 40 * k, 10, 0.2), 4.0));
    both((k) => strawberry(s, [17 * k, 5.6, 0.5], 0.9, [[30, 3], [0, 4], [-26, 3]]));
    both((k) => bush(s, [9.5 * k, 0.8, -7.5], 1.1, '#4fb040', '#ff4a63'));
  },
  Citrus(s) {
    s.box([0, 4.8, 1], [27, 9.4, 9], '#fff1d8');
    s.box([0, 9.9, 1], [29, 1.3, 10.6], '#ff9b2f', soft);
    s.box([0, 0.9, 1], [28, 1.4, 10], '#d96a0b', soft);
    door(s, CF.at(0, 0.6, -3.7), 5, 7.2, '#7ccf3a', '#ffffff');
    both((k) => windowRound(s, CF.at(8.6 * k, 5.4, -3.7), 3.7));
    slice(s, CF.at(0, 21.8, 0), 11.6, 3, '#ff8a1f', '#ffb347');
    both((k) => slice(s, CF.at(16.4 * k, 11.6, 1).mul(CF.rot(0, 0, 12 * k)), 5.4, 2.2, '#6cc52f', '#b9ec6e'));
    s.ell([5.6, 33.6, 0], [7, 0.9, 3.4], '#57c84d', { ...soft, rot: [0, 18, 24] });
    s.ell([-1.2, 34.4, 0], [6, 0.9, 3.0], '#45b03c', { ...soft, rot: [0, -14, -28] });
    both((k) => {
      s.box([18 * k, 2.2, -4.5], [6.6, 3.4, 5], '#c98a4b');
      s.box([18 * k, 2.2, -7.1], [7, 0.8, 0.4], '#a8703c', soft);
      [[-1.8, 0], [0, -0.6], [1.8, 0], [-0.8, 1.4], [1.0, 1.3]].forEach(([x, z], i) => s.ball([18 * k + x, 4.6 + (i > 2 ? 0.4 : 0), -4.7 + z], 2.5, '#ff9b2f', soft));
    });
  },
  Honey(s) {
    [23, 24.2, 23.6, 21.8, 18.8, 14.8, 9.8, 4.6].forEach((w, i) => s.ell([0, 2.2 + i * 3.3, 0], [w, 4.7, w * 0.72], i % 2 ? '#ffd75a' : '#ffc125'));
    s.disc([0, 5.6, -8.6], 7.2, 1.2, '#b87a10', soft);
    s.disc([0, 5.6, -8.9], 5.8, 1.2, '#4a2a12', soft);
    both((k) => windowRound(s, CF.at(7.4 * k, 13.2, -7.2).mul(CF.rot(0, -18 * k, 0)), 3.4, '#ffb52e', '#b87a10'));
    [[0, 23.0, -5.1, 2.6, 5], [-4.6, 20, -6.0, 2.2, 6.4], [4.4, 20.6, -5.8, 2.2, 4.6], [-9.2, 14.5, -6.0, 2.0, 4.4], [9.6, 15.2, -5.4, 1.9, 5.4]].forEach(([x, y, z, w, h]) => s.ell([x, y, z], [w, h, 1.6], '#ff9d1e', { ...soft, reflectance: 0.12 }));
    s.ell([0, 26.2, 0], [9.5, 2.6, 7.4], '#ff9d1e', { ...soft, reflectance: 0.12 });
    both((k) => {
      s.cyl([17.4 * k, 4.6, 0], 7.6, 8.6, '#ffab2e', { reflectance: 0.08 });
      s.cyl([17.4 * k, 9.3, 0], 6.6, 0.9, '#ffffff', soft);
      s.cyl([17.4 * k, 10.2, 0], 7.4, 1.4, k < 0 ? '#ff5a7a' : '#59d8ff', soft);
      s.disc([17.4 * k, 4.8, -3.6], 4.4, 0.7, '#fff6d8', soft);
      [0, 60, 120].forEach((a) => s.box(CF.at(17.4 * k, 4.8, -3.95).mul(CF.rot(0, 0, a)), [2.4, 1.38, 0.24], '#ffc125', tiny));
    });
  },
  Leaf(s) {
    s.cyl([0, 9, 1], 8.6, 18, '#a86a35');
    [0, 72, 144, 216, 288].forEach((a) => s.add('ell', [3.6, 3.4, 8], CF.at(0, 0.9, 1).mul(CF.rot(0, a, 0)).mul(CF.at(0, 0, -5)), '#935a2b', soft));
    both((k) => s.seg([2 * k, 14, 1], [11 * k, 21, 1], 3, '#a86a35', soft));
    [[0, 27, 1, 19, 13, 15], [-10.5, 23, 0, 14, 11, 13], [10.5, 23, 0, 14, 11, 13], [-5, 31, -1, 12, 9, 11], [6, 31.5, 0, 12, 9, 11], [0, 22, 5, 16, 10, 12], [-14.5, 19.5, 2, 8, 7, 8], [14.5, 19.5, 2, 8, 7, 8]].forEach(([x, y, z, a, b, c], i) => s.ell([x, y, z], [a, b, c], ['#5ecb4f', '#4db841', '#6fdc5f'][i % 3], soft));
    s.box([0, 11.6, -4.6], [13, 7.6, 7], '#e0a662');
    [9.2, 11.2, 13.2].forEach((y) => s.box([0, y, -8.16], [13.1, 0.24, 0.2], '#b97a3c', tiny));
    s.wedge([0, 17.6, -7.0], [16, 4.6, 4.8], '#ff7a5c', soft);
    s.wedge([0, 17.6, -2.2], [16, 4.6, 4.8], '#ff7a5c', { ...soft, rot: [0, 180, 0] });
    door(s, CF.at(0, 8.0, -8.1), 3.4, 5.4, '#7a4a22', '#ffffff');
    both((k) => windowRound(s, CF.at(4.4 * k, 12.2, -8.1), 2.3));
    s.box([0, 7.5, -7.4], [16, 0.7, 5], '#b97a3c');
    both((k) => s.cyl([0.95 * k, 4, -9.8], 0.36, 7.6, '#7a4a22', soft));
    for (let i = 0; i < 7; i++) s.box([0, 1 + i * 1.05, -9.8], [2.3, 0.32, 0.36], '#e0a662', soft);
    both((k) => {
      s.cyl([15 * k, 3, -4], 3, 6, '#fff0d2');
      s.ell([15 * k, 7, -4], [10, 6, 10], k < 0 ? '#ff5a5f' : '#9a62ff', soft);
      s.ell([15 * k, 5.4, -4], [8.8, 2, 8.8], '#ffe3bd', soft);
      const E = { c: [15 * k, 7, -4], r: [5, 3, 5] };
      [[0, 25, 1.9], [48, 34, 1.4], [-46, 30, 1.6], [10, 66, 1.5]].forEach(([y, p, d]) => s.ell(s.on(E, y, p), [d, d, 0.4], '#ffffff', tiny));
      s.cyl([9.5 * k, 14.2, -7.4], 0.12, 5, '#ffffff', tiny);
      s.ball([9.5 * k, 11.2, -7.4], 1.7, '#ffe9a8', { ...soft, material: 'Neon' });
    });
  },
  Lagoon(s) {
    s.ell([0, 0.2, -1], [47, 3.6, 17], '#ffe6ac', soft);
    for (let i = 0; i < 9; i++) {
      const a = -64 + i * 16;
      s.add('ell', [5.4, 25, 4.6], CF.at(0, 2.5, 2).mul(CF.rot(0, 0, -a)).mul(CF.at(0, 13.4 - Math.abs(a) * 0.035, 0)), i % 2 ? '#ff9fc6' : '#ffc4dc', soft);
      s.add('ell', [2.0, 20, 1.6], CF.at(0, 2.5, -0.4).mul(CF.rot(0, 0, -a)).mul(CF.at(0, 13.2 - Math.abs(a) * 0.035, 0)), i % 2 ? '#ffb8d4' : '#fff0f7', soft);
    }
    s.ell([0, 3.2, 0.4], [15, 7, 8], '#ff86b4');
    s.ball([0, 8.0, -5.6], 8.8, '#fff8ff', { reflectance: 0.14 });
    s.ell([-2.0, 10.6, -9.0], [2.2, 1.3, 0.6], '#ffffff', { ...tiny, rot: [-18, 14, 24] });
    both((k) => {
      const c = k < 0 ? '#ff6f61' : '#ff9d2e';
      s.tube([[16 * k, 0, -2], [16 * k, 6, -2], [14 * k, 10, -2.4], [13.6 * k, 14, -2]], 1.8, c, soft);
      s.tube([[16 * k, 5, -2], [19 * k, 8.4, -1.6], [19.4 * k, 13, -2]], 1.5, c, soft);
      s.tube([[14.6 * k, 9, -2.2], [11.4 * k, 11.6, -3]], 1.2, c, soft);
      [[21, 9, '#2fd0c8'], [22.4, 7, '#4fb040'], [10.6, 6.6, '#4fb040']].forEach(([x, h, col], i) => {
        for (let j = 0; j < 4; j++) s.ell([k * x + (j % 2 ? 0.35 : -0.35), 1 + j * h * 0.24, -5 + i], [1.0, h * 0.36, 0.6], col, { ...soft, rot: [0, 0, j % 2 ? 12 : -12] });
      });
      s.star([20 * k, 2.6, -7.6], 1.5, 0.9, '#ff8f70', { ...soft, rot: [-52, 0, 18] });
    });
    [[-7, 1.9, -8.6, 2.2], [7.6, 1.7, -8.2, 1.8], [11, 2, -6.8, 2.4]].forEach(([x, y, z, d]) => s.ell([x, y, z], [d, d * 0.7, d], '#e4d6ff', soft));
  },
  Frost(s) {
    s.ell([0, 0.2, -1], [48, 4.2, 18], '#ffffff', soft);
    s.box([0, 6, 1], [30, 11, 7], '#bfe1ff');
    for (let i = 0; i < 7; i++) s.box([-13 + i * 4.33, 12.4, -1.6], [2.4, 2, 1.6], '#e6f4ff', soft);
    s.cyl([0, 11.5, 1], 13.5, 22, '#d8edff');
    s.cyl([0, 22.8, 1], 15.4, 1.4, '#8fcaff', soft);
    [[13, 24.4], [10.6, 26.6], [8, 28.8], [5.4, 31], [2.8, 33.2]].forEach(([d, y], i) => s.cyl([0, y, 1], d, 2.4, i % 2 ? '#5db4ff' : '#3f97ea', soft));
    s.ball([0, 35.6, 1], 2.4, '#ffffff', { ...soft, material: 'Neon' });
    s.ell([0, 23.9, 1], [15.2, 2.0, 15.2], '#ffffff', soft);
    both((k) => {
      s.cyl([15.6 * k, 8.4, 0], 8.4, 16.4, '#d8edff');
      s.cyl([15.6 * k, 16.8, 0], 9.8, 1.2, '#8fcaff', soft);
      s.ell([15.6 * k, 17.6, 0], [9.6, 1.7, 9.6], '#ffffff', soft);
      [[8, 18.6], [6, 20.6], [4, 22.6], [2, 24.6]].forEach(([d, y], i) => s.cyl([15.6 * k, y, 0], d, 2.2, i % 2 ? '#5db4ff' : '#3f97ea', soft));
      s.ball([15.6 * k, 26.2, 0], 1.7, '#ffffff', { ...soft, material: 'Neon' });
      windowRound(s, CF.at(15.6 * k, 11, -4.1), 2.6, '#8ff0ff');
      crystal(s, [10 * k, 0, -7], 7, 2.2, [-8, -12 * k], '#9fdcff');
      crystal(s, [12.4 * k, 0, -7.6], 5, 1.7, [-6, 16 * k], '#c8efff');
      crystal(s, [21.5 * k, 0, -3], 8, 2.4, [-4, -14 * k], '#9fdcff');
    });
    door(s, CF.at(0, 0.6, -5.9), 5.2, 8, '#3f97ea', '#ffffff');
    windowRound(s, CF.at(0, 16, -5.9), 4, '#8ff0ff');
    // snowman
    s.ball([-6.4, 3, -9], 4.2, '#ffffff', soft); s.ball([-6.4, 6, -9], 3.1, '#ffffff', soft); s.ball([-6.4, 8.3, -9], 2.3, '#ffffff', soft);
    s.ell([-6.4, 8.2, -10.4], [0.4, 0.4, 1.5], '#ff8a1f', tiny);
    both((k) => s.ball([-6.4 + 0.45 * k, 8.7, -10.0], 0.36, '#1b1230', tiny));
    s.cyl([-6.4, 9.5, -9], 2.7, 0.3, '#2a1a52', soft); s.cyl([-6.4, 10.4, -9], 1.8, 1.7, '#2a1a52', soft);
    s.cyl([-6.4, 7.2, -9], 2.7, 0.5, '#ff5a7a', soft);
  },
  Magic(s) {
    s.ell([0, 0.1, 0], [46, 3.4, 16], '#7c4fe0', soft);
    [13.8, 13.1, 12.5, 12.0, 11.6].forEach((d, i) => s.cyl([0, 2.2 + i * 4, 1], d, 4.1, i % 2 ? '#b99bff' : '#a582f7'));
    [6, 14].forEach((y) => s.cyl([0, y, 1], 13.8, 0.7, '#ffd23f', soft));
    s.cyl([0, 22.6, 1], 23, 1.3, '#4a1fb0', soft);
    s.cyl([0, 23.8, 1], 13.6, 1.8, '#ffd23f', soft);
    [[13, 25.6, 0], [11, 27.8, 0.2], [9, 30, 0.7], [7, 32.1, 1.5], [5, 34.1, 2.7], [3.1, 35.9, 4.2]].forEach(([d, y, x], i) => s.cyl([x, y, 1], d, 2.6, i % 2 ? '#5a2bc0' : '#6a37d6', { ...soft, rot: [0, 0, -i * 5] }));
    s.star([6.0, 37.4, 1], 1.7, 1.0, '#ffe14d', { ...soft, material: 'Neon' });
    [[-3.6, 27, -5.4], [3.4, 29.4, -4.0], [0.4, 26, -6.4]].forEach(([x, y, z], i) => s.star([x, y, z], 0.8, 0.5, '#ffe14d', { ...tiny, material: 'Neon', rot: [0, 0, i * 20] }));
    door(s, CF.at(0, 0.6, -6.1), 4.8, 7.4, '#5a2bc0', '#ffd23f');
    windowRound(s, CF.at(0, 17.4, -5.2), 3.8, '#ffe9a0', '#ffd23f');
    both((k) => windowRound(s, CF.at(4.4 * k, 10.6, -4.6).mul(CF.rot(0, -38 * k, 0)), 2.2, '#ffe9a0', '#ffd23f'));
    s.cyl([14.6, 6.5, 1], 7.4, 13, '#a582f7');
    s.cyl([14.6, 13.4, 1], 10, 0.9, '#4a1fb0', soft);
    [[7, 14.8], [5.2, 16.8], [3.4, 18.8], [1.8, 20.6]].forEach(([d, y], i) => s.cyl([14.6, y, 1], d, 2.3, i % 2 ? '#5a2bc0' : '#6a37d6', soft));
    s.ball([14.6, 22.4, 1], 1.5, '#ffd23f', { ...soft, material: 'Neon' });
    windowRound(s, CF.at(14.6, 8.6, -2.8), 2.4, '#ffe9a0', '#ffd23f');
    [[-18, 9, '#ff6bf0', -10], [-15.4, 6, '#6ff0ff', 14], [-20.6, 5.4, '#6ff0ff', -22], [20.6, 7, '#ff6bf0', 12], [22.4, 4.6, '#6ff0ff', 26]].forEach(([x, h, c, t]) => crystal(s, [x, 0, -4], h, 2, [-6, -t], c, true));
    // bubbling cauldron
    s.ell([-10.4, 2.8, -6], [6.4, 5.2, 6.4], '#3a2a63'); s.cyl([-10.4, 4.9, -6], 6.0, 0.8, '#2a1a52', soft); s.cyl([-10.4, 5.1, -6], 5.0, 0.7, '#7dff6b', { ...soft, material: 'Neon' });
    [[-11.4, 5.9, -6.6, 1.3], [-9.6, 6.3, -5.4, 1.0], [-10.4, 7.4, -6.2, 0.8]].forEach(([x, y, z, d]) => s.ball([x, y, z], d, '#a8ff9a', { ...soft, material: 'Neon', transparency: 0.2 }));
  },
  Candy(s) {
    s.ell([0, 0.1, 0], [48, 3.4, 18], '#fff0fa', soft);
    const tier = (d, y, h, c, f) => {
      s.cyl([0, y + h / 2, 2], d, h, c);
      s.cyl([0, y + h, 2], d + 0.8, 1.1, f, soft);
      const n = Math.round(d / 2.1);
      for (let i = 0; i < n; i++) {
        const a = -84 + (168 * i) / (n - 1);
        s.add('ell', [2.5, 2.4 + (i % 3) * 1.1, 1.5], CF.at(0, y + h - 0.6 - (i % 3) * 0.4, 2).mul(CF.rot(0, a, 0)).mul(CF.at(0, 0, -d / 2 - 0.1)), f, soft);
      }
    };
    tier(26, 0.4, 8, '#ffa9dd', '#ffffff');
    tier(19, 8.6, 7, '#fff3b8', '#ff7ad0');
    tier(12.4, 15.8, 6.4, '#a8ecff', '#ffffff');
    s.ell([0, 23.2, 2], [8, 3, 8], '#ffffff', soft); s.ell([0, 25.0, 2], [5.4, 2.6, 5.4], '#ffffff', soft);
    s.ball([0, 28, 2], 4.4, '#ff2f52', soft); s.ell([-1, 29.2, 0.2], [0.9, 0.7, 0.4], '#ffffff', tiny);
    s.tube([[0, 30, 2], [0.7, 32, 2], [2, 33.4, 2]], 0.4, '#3f9e3a', soft);
    door(s, CF.at(0, 0.6, -11.2), 5, 6.6, '#8a4a22', '#ffffff');
    both((k) => {
      windowRound(s, CF.at(7.8 * k, 4.4, -8.6).mul(CF.rot(0, -36 * k, 0)), 2.6);
      // ice cream towers
      [[2.2, 1.2], [3.4, 3.6], [4.6, 6], [5.8, 8.4]].forEach(([d, y], i) => s.cyl([18 * k, y, 0], d, 2.5, i % 2 ? '#e0a662' : '#d1924d'));
      s.cyl([18 * k, 10, 0], 7, 1.0, '#e0a662', soft);
      s.ball([18 * k, 13, 0], 6.8, k < 0 ? '#ff9fd6' : '#a8f0c6', soft);
      s.ball([18 * k, 17.4, 0], 5.4, '#fff6d8', soft);
      s.ball([18 * k, 20.8, 0], 1.9, '#ff2f52', soft);
      s.ell([18 * k, 10.6, 0], [8, 1.8, 8], k < 0 ? '#ff9fd6' : '#a8f0c6', soft);
      lollipop(s, [11.6 * k, 0.4, -9], 8, 5.2, k < 0 ? ['#ff5a7a', '#ffffff', '#ff5a7a', '#ffffff'] : ['#59d8ff', '#ffffff', '#59d8ff', '#ffffff']);
      [[14.6, '#7dff9a'], [17.4, '#ffd23f'], [20.2, '#b48bff']].forEach(([x, c]) => s.ell([x * k, 1.7, -7.4], [2.4, 2.8, 2.4], c, soft));
    });
  },
};

function fencePost(s, t, x, z, corner) {
  const y = 0.6;
  const h = corner ? 4.6 : 3.6;
  switch (t.id) {
    case 'Berry': s.cyl([x, y + h / 2, z], 0.9, h, '#ffffff', soft); s.ell([x, y + h + 0.4, z], [1.4, 1.5, 1.4], '#ff4a63', soft); s.ell([x, y + h + 1.1, z], [1.3, 0.4, 1.3], '#57c84d', tiny); break;
    case 'Citrus': s.cyl([x, y + h / 2, z], 0.85, h, '#fff1d8', soft); s.ball([x, y + h + 0.5, z], 1.6, '#ff9b2f', soft); s.ell([x + 0.4, y + h + 1.4, z], [1.1, 0.24, 0.6], '#57c84d', { ...tiny, rot: [0, 0, 22] }); break;
    case 'Honey': s.cyl([x, y + h / 2, z], 0.9, h, '#b87a10', soft); [0, 60, 120].forEach((a) => s.box(CF.at(x, y + h + 0.5, z).mul(CF.rot(0, 0, a)), [1.7, 0.98, 0.8], '#ffc125', soft)); break;
    case 'Leaf': s.cyl([x, y + h / 2, z], 1.05, h, '#a86a35', soft); s.cyl([x, y + h + 0.05, z], 0.8, 0.14, '#f0c890', tiny); s.ell([x + 0.4, y + h - 0.4, z], [1.4, 1.2, 1.4], '#5ecb4f', soft); break;
    case 'Lagoon': s.cyl([x, y + h / 2, z], 0.95, h, '#c98a4b', soft); s.ball([x, y + h + 0.55, z], 1.5, '#fff8ff', { ...soft, reflectance: 0.12 }); break;
    case 'Frost': crystal(s, [x, y, z], h + 1.4, 1.1, [0, 0], '#9fdcff'); break;
    case 'Magic': s.box([x, y + h / 2, z], [0.8, h, 0.8], '#5a2bc0', soft); s.ell([x, y + h + 0.8, z], [0.8, 1.8, 0.8], '#ff6bf0', { ...soft, material: 'Neon' }); break;
    default: stripes(s, [x, y, z], [x, y + h, z], 0.85, '#ffffff', '#ff5fa2', 5, soft); s.ball([x, y + h + 0.45, z], 1.4, '#ffffff', soft);
  }
}
const RAIL = { Berry: '#ffffff', Citrus: '#ffcf8a', Honey: '#ffd75a', Leaf: '#c98a4b', Lagoon: '#fff0c8', Frost: '#e6f4ff', Magic: '#8a5cf0', Candy: '#ffb8e4' };

function gatePillar(s, t, k) {
  const x = 7.4 * k, z = -22;
  s.cyl([x, 1.1, z], 3.6, 1.2, t.dark);
  switch (t.id) {
    case 'Berry': s.cyl([x, 6, z], 2.2, 10, '#ffffff'); strawberry(s, [x, 14.4, z], 0.42, [[10, 4], [-20, 3]]); break;
    case 'Citrus': s.cyl([x, 6, z], 2.3, 10, '#fff1d8'); [3, 6, 9].forEach((y) => s.cyl([x, y, z], 2.6, 0.5, '#ff9b2f', soft)); s.ball([x, 12.8, z], 3.8, '#ff9b2f', soft); s.ell([x + 1, 14.9, z], [2.8, 0.5, 1.4], '#57c84d', { ...soft, rot: [0, 0, 24] }); break;
    case 'Honey': for (let i = 0; i < 6; i++) s.ell([x, 1.9 + i * 1.75, z], [3.4 - i * 0.14, 2.5, 3.4 - i * 0.14], i % 2 ? '#ffd75a' : '#ffc125'); s.cyl([x, 4, z], 2, 7, '#ffc125'); s.ell([x, 12.2, z], [2.4, 2.2, 2.4], '#ff9d1e', { ...soft, reflectance: 0.12 }); break;
    case 'Leaf': s.cyl([x, 6, z], 2.6, 10.4, '#a86a35'); s.ell([x, 12, z], [6, 4.6, 5.4], '#5ecb4f', soft); s.ell([x + 1.6 * k, 10.6, z - 0.6], [4, 3.4, 3.6], '#4db841', soft); break;
    case 'Lagoon': s.tube([[x, 0.6, z], [x + 0.4 * k, 5, z], [x - 0.2 * k, 11, z]], 2.2, '#ff8f70'); s.tube([[x + 0.4 * k, 5, z], [x + 2.6 * k, 7.6, z], [x + 2.8 * k, 10, z]], 1.3, '#ff8f70', soft); s.ball([x, 13, z], 3, '#fff8ff', { ...soft, reflectance: 0.14 }); break;
    case 'Frost': s.box([x, 6, z], [2.6, 10.4, 2.6], '#bfe1ff'); s.box([x, 11.6, z], [3.4, 1, 3.4], '#ffffff', soft); crystal(s, [x, 12, z], 5, 1.8, [0, 0], '#9fdcff'); break;
    case 'Magic': s.box([x, 6, z], [2.3, 10.4, 2.3], '#6a37d6'); s.box([x, 6, z], [2.6, 0.6, 2.6], '#ffd23f', soft); s.box([x, 11.4, z], [3.2, 0.9, 3.2], '#ffd23f', soft); s.ell([x, 14.2, z], [1.7, 4.0, 1.7], '#6ff0ff', { ...soft, material: 'Neon' }); break;
    default: stripes(s, [x, 0.6, z], [x, 11.4, z], 2.2, '#ffffff', '#ff5fa2', 8); s.disc([x, 13.6, z], 4.6, 1.1, '#ff7ad0', soft); s.disc([x, 13.6, z], 3.2, 1.3, '#ffffff', soft); s.disc([x, 13.6, z], 1.8, 1.5, '#7fe3ff', soft);
  }
}
function gateArch(s, t) {
  const arc = (r, n, fn) => { for (let i = 0; i <= n; i++) { const a = Math.PI * (i / n); fn(-Math.cos(a) * r, Math.sin(a), i); } };
  switch (t.id) {
    case 'Berry': arc(6.6, 12, (x, k, i) => s.ell([x, 10.9 + k * 1.4, -22], [2.0, 1.5, 1.7], i % 2 ? '#57c84d' : '#45b03c', soft)); break;
    case 'Citrus': arc(6.4, 8, (x, k, i) => s.ball([x, 10.8 + k * 1.3, -22], 2.0, i % 2 ? '#ffb347' : '#ff9b2f', soft)); break;
    case 'Honey': s.box([0, 11.5, -22], [15, 1.5, 2], '#ffc125', soft); [-5.4, -3, -0.6, 2, 4.6].forEach((x, i) => s.ell([x, 10.6 - (i % 2) * 0.5, -22.4], [1.5, 2.6, 1.5], '#ff9d1e', { ...soft, reflectance: 0.12 })); break;
    case 'Leaf': arc(6.8, 11, (x, k, i) => s.ell([x, 11.0 + k * 1.6, -22 + (i % 2) * 0.5], [2.6, 2.1, 2.3], ['#5ecb4f', '#4db841', '#7de06c'][i % 3], soft)); break;
    case 'Lagoon': arc(6.8, 13, (x, k, i) => s.ball([x, 11 + k * 1.2, -22], 1.5, i % 2 ? '#c9f7f3' : '#2fd0c8', { ...soft, transparency: i % 2 ? 0.2 : 0 })); break;
    case 'Frost': s.box([0, 11.5, -22], [15.6, 1.5, 2.2], '#e6f4ff', soft); [-5.6, -4, -2.4, -0.8, 0.8, 2.4, 4, 5.6].forEach((x, i) => s.ell([x, 10.4 - (i % 3) * 0.35, -22.5], [0.7, 2.2 + (i % 3) * 0.7, 0.7], '#9fdcff', { ...soft, transparency: 0.1 })); break;
    case 'Magic': s.box([0, 11.6, -22], [15, 1.3, 1.8], '#5a2bc0', soft); s.box([0, 12.4, -22], [15.4, 0.4, 2.2], '#ffd23f', soft); [-4.5, 0, 4.5].forEach((x) => s.star([x, 11.5, -23.1], 0.62, 0.4, '#ffe14d', { ...tiny, material: 'Neon' })); break;
    default: arc(6.4, 9, (x, k, i) => s.ell([x, 11 + k * 1.3, -22], [2.3, 1.9, 2.1], ['#ffb8e4', '#a8ecff', '#fff3b8'][i % 3], soft));
  }
}

/** Build one base in world space. */
export function buildBase(index) {
  const t = THEMES[index];
  const cf = facing(BASE_RADIUS, index * 45);
  const make = (fn) => { const s = new Shapes(cf); fn(s); return s.parts; };

  const structure = make((s) => {
    s.box([0, -0.1, 0], [46.4, 1.0, 46.4], t.dark, { name: 'Foundation' });
    s.box([0, 0.0, 0], [45.2, 1.2, 45.2], t.main, { name: 'Trim' });
    s.box([0, 0.02, 0], [43.6, 1.24, 43.6], t.floor, { name: 'Floor' });
    // checker tiles + carpet
    for (let i = 0; i < 5; i++) for (let j = 0; j < 5; j++) if ((i + j) % 2 === 0) s.box([-17.4 + i * 8.7, 0.62, -17.4 + j * 8.7], [8.7, 0.08, 8.7], mix(t.floor, t.main, 0.13), tiny);
    s.box([0, 0.64, -5], [7.6, 0.12, 34], t.main, tiny);
    s.box([0, 0.66, -5], [6.4, 0.14, 34], mix(t.light, '#ffffff', 0.3), tiny);
    [-17, -11, -5].forEach((z) => s.box([0, 0.69, z], [2.2, 0.12, 2.2], t.accent, { ...tiny, rot: [0, 45, 0] }));
    // fence
    const side = [];
    for (let i = 0; i <= 8; i++) side.push(-22 + i * 5.5);
    both((k) => {
      side.forEach((z, i) => fencePost(s, t, 22 * k, z, i === 0 || i === 8));
      [1.9, 3.4].forEach((y) => s.box([22 * k, y, 0], [0.4, 0.55, 44], RAIL[t.id], { solid: false }));
      [13.4, 17.7].forEach((x) => fencePost(s, t, x * k, -22, false));
      [1.9, 3.4].forEach((y) => s.box([15.4 * k, y, -22], [13, 0.55, 0.4], RAIL[t.id], { solid: false }));
      gatePillar(s, t, k);
    });
    [-14.6, -7.3, 0, 7.3, 14.6].forEach((x) => fencePost(s, t, x, 22, false));
    [1.9, 3.4].forEach((y) => s.box([0, y, 22], [44, 0.55, 0.4], RAIL[t.id], { solid: false }));
    gateArch(s, t);
    // garden strip behind the yard
    both((k) => { bush(s, [19 * k, 0, 26.5], 1.1, '#4fb040', t.main); bush(s, [12.6 * k, 0, 27.5], 0.9, '#5cc24a'); flower(s, [16 * k, 0, 25.2], t.main, 1.5); });
  });
  const facade = make((s) => s.within(CF.at(0, 0, 0), () => FACADE[t.id](s))).map((p) => {
    // facades are authored at 1:1 and enlarged so they rise above the gate sign
    const local = cf.inverse().mul(p.cf);
    return { ...p, size: p.size.map((n) => n * FACADE_SCALE), cf: cf.mul(CF.at(0, 0, 44)).mul(new CF(local.p.map((n) => n * FACADE_SCALE), local.r)) };
  });

  const sign = make((s) => {
    s.box([0, 13.5, -23.5], [13.4, 4.0, 0.8], t.dark, soft);
    s.box([0, 13.5, -23.6], [12.7, 3.4, 0.9], mix(t.main, '#ffffff', 0.04), { ...soft, name: 'Board', gui: { kind: 'baseSign', text: t.name, faces: ['Front', 'Back'] } });
    both((k) => s.ball([6.7 * k, 13.5, -23.5], 1.3, '#ffc933', soft));
  });
  const lock = make((s) => {
    s.cyl([8.6, 1.1, -17.7], 3.4, 1.0, '#3a2a63');
    s.cyl([8.6, 2.0, -17.7], 2.6, 1.0, '#ffffff');
    s.cyl([8.6, 2.6, -17.7], 2.7, 0.3, '#ffc933', soft);
    s.ell([8.6, 2.9, -17.7], [2.1, 1.3, 2.1], '#ff3f5e', { ...soft, name: 'Button', material: 'Neon' });
    s.within(CF.at(8.6, 5.9, -17.7), () => {
      s.box([0, 0, 0], [1.9, 1.5, 0.7], '#ffc933', soft);
      both((k) => s.cyl([0.55 * k, 1.05, 0], 0.32, 1.0, '#dfe6f5', soft));
      s.cyl([0, 1.6, 0], 0.32, 1.35, '#dfe6f5', { ...soft, rot: [0, 0, 90] });
      s.ball([0, 0.05, -0.36], 0.5, '#3a2a63', tiny);
    });
  });
  const terminal = make((s) => {
    s.box([-8.6, 1.0, -17.7], [3.8, 0.8, 3.0], '#3a2a63');
    s.box([-8.6, 2.9, -17.5], [3.2, 3.4, 2.2], '#3da9ff');
    s.box([-8.6, 5.3, -17.2], [3.4, 2.6, 0.7], '#ffffff', { ...soft, rot: [-10, 0, 0] });
    s.box([-8.6, 5.3, -17.45], [2.9, 2.1, 0.6], '#1f2f6b', { ...soft, rot: [-10, 0, 0], name: 'Screen' });
    s.within(CF.at(-8.6, 5.25, -17.85).mul(CF.rot(-10, 0, 0)), () => {
      s.tri([0, 0.0, 0], 1.5, 0.85, 0.2, '#5dff8a', { ...tiny, material: 'Neon' });
      s.box([0, -0.42, 0], [0.62, 0.85, 0.2], '#5dff8a', { ...tiny, material: 'Neon' });
    });
    [-0.9, 0, 0.9].forEach((x, i) => s.ball([-8.6 + x, 4.0, -18.7], 0.52, ['#ff5a7a', '#ffd23f', '#5fd35a'][i], tiny));
  });

  // gate leaves: stored open, the client swings them shut
  const gates = [-1, 1].map((k) => {
    const hinge = cf.mul(CF.at(6.0 * k, 0.7, -22));
    const angle = 100 * k;
    const s = new Shapes(hinge.mul(CF.rot(0, angle, 0)));
    const w = 5.9;
    for (let i = 0; i < 4; i++) {
      const x = -k * (0.55 + i * 1.6);
      s.cyl([x, 4.0, 0], 0.55, 8.0, i % 2 ? '#ffffff' : t.main, soft);
      s.ball([x, 8.3, 0], 0.85, '#ffc933', soft);
    }
    [1.2, 4.2, 7.2].forEach((y) => s.box([-k * w / 2, y, 0], [w, 0.5, 0.45], t.dark, soft));
    s.disc([-k * (w - 0.7), 4.2, 0], 1.7, 0.75, '#ffc933', soft);
    return { name: k < 0 ? 'GateL' : 'GateR', hinge: hinge.mul(CF.rot(0, angle, 0)), angle, parts: s.parts };
  });

  const anims = [];
  const anim = (name, at, attrs, fn) => {
    const pivot = cf.mul(CF.at(...at));
    const s = new Shapes(pivot);
    fn(s);
    anims.push({ name: `${t.id}_${name}`, pivot, attrs, parts: s.parts.map((p) => ({ ...p, solid: false })) });
  };
  if (t.id === 'Honey') [[-12, 26, 30, 40], [13, 31, 31, -34], [0, 21, 26, 26]].forEach(([x, y, z, sp], i) =>
    anim('Bee' + i, [x, y, z], { SpinY: sp, Bob: 0.9, BobSpeed: 2.2 + i * 0.4 }, (s) => bee(s, CF.at(3.4, 0, 0).mul(CF.rot(0, sp > 0 ? 0 : 180, 0)), 0.95)));
  if (t.id === 'Magic') {
    anim('Moon', [-18, 34, 42], { Bob: 1.0, BobSpeed: 1.1, SwayZ: 8, SwaySpeed: 0.9 }, (s) => {
      for (let i = 0; i < 9; i++) { const a = -110 + i * 27.5; s.add('ell', [2.9, 1.1 + Math.sin((i / 8) * Math.PI) * 1.9, 1.4], CF.rot(0, 0, a).mul(CF.at(0, 4.2, 0)), '#ffe58a', { material: 'Neon' }); }
      s.star([1.0, 0.6, 0], 0.9, 0.6, '#ffffff', { material: 'Neon' });
    });
  }
  if (t.id === 'Lagoon') [[-10, 26, 32, 3.4], [12, 32, 33, 2.8], [3, 41, 38, 2.2]].forEach(([x, y, z, d], i) =>
    anim('Bubble' + i, [x, y, z], { Bob: 1.8, BobSpeed: 0.9 + i * 0.3 }, (s) => { s.ball([0, 0, 0], d * 1.5, '#d5fbff', { transparency: 0.55, noShadow: true }); s.ell([-0.4 * d, 0.42 * d, -0.45 * d], [0.4 * d, 0.24 * d, 0.14 * d], '#ffffff', { noShadow: true }); }));
  if (t.id === 'Berry') anim('Butterfly', [0, 27, 27], { SpinY: 30, Bob: 1.6, BobSpeed: 1.8 }, (s) => {
    [[5, '#ffd23f'], [-6, '#ffffff']].forEach(([x, c]) => { s.ell([x, 0, 0], [0.4, 0.4, 1.7], '#3a2a1a'); both((k) => { s.ell([x + 0.8 * k, 0.35, -0.2], [1.6, 0.14, 1.5], c, { rot: [0, 0, 26 * k] }); s.ell([x + 0.6 * k, 0.25, 0.7], [1.1, 0.14, 1.0], c, { rot: [0, 0, 26 * k] }); }); });
  });
  if (t.id === 'Candy') anim('Donut', [0, 53, 46], { SpinY: 24, Bob: 0.8, BobSpeed: 1.2 }, (s) => {
    for (let i = 0; i < 12; i++) { s.add('ell', [3.4, 2.4, 2.4], CF.rot(0, 0, i * 30).mul(CF.at(0, 3.1, 0)), '#e0a662'); s.add('ell', [3.2, 2.1, 2.7], CF.rot(0, 0, i * 30).mul(CF.at(0, 3.15, 0)), '#ff7ad0'); }
    for (let i = 0; i < 12; i++) both((k) => s.add('ell', [0.3, 0.9, 0.3], CF.rot(0, 0, i * 30 + 14).mul(CF.at(0, 3.1 + (i % 3 - 1) * 0.6, -1.32 * k)).mul(CF.rot(0, 0, i * 50)), ['#ffffff', '#ffe14d', '#7fe3ff'][i % 3]));
  });
  if (t.id === 'Frost') anim('Flake', [0, 57, 45], { SpinY: 36, Bob: 0.7, BobSpeed: 1.3 }, (s) => { [0, 60, 120].forEach((a) => { s.box(CF.rot(0, 0, a), [0.7, 7.6, 0.7], '#e9fbff', { material: 'Neon' }); both((k) => s.box(CF.rot(0, 0, a).mul(CF.at(0, 2.5 * k, 0)), [2.6, 0.55, 0.6], '#9fe6ff', { material: 'Neon' })); }); });
  if (t.id === 'Citrus') anim('Sun', [22, 40, 44], { SpinZ: 22 }, (s) => { s.ball([0, 0, 0], 5, '#ffe14d', { material: 'Neon' }); for (let i = 0; i < 8; i++) s.add('ell', [1.1, 2.6, 1.0], CF.rot(0, 0, i * 45).mul(CF.at(0, 4.2, 0)), '#ffb020', { material: 'Neon' }); });
  if (t.id === 'Leaf') anim('Birds', [0, 53, 44], { SpinY: 22, Bob: 1.2, BobSpeed: 1.5 }, (s) => [[9, '#59b8ff'], [-9, '#ff7a5c']].forEach(([x, c]) => { const f = x > 0 ? 180 : 0; s.within(CF.at(x, 0, 0).mul(CF.rot(0, f, 0)), () => { s.ell([0, 0, 0], [1.9, 1.8, 2.7], c); s.ball([0, 0.9, -1.3], 1.6, c); s.ell([0, 0.8, -2.2], [0.5, 0.4, 0.9], '#ffb020'); both((k) => { s.ell([1.7 * k, 0.5, 0.2], [2.6, 0.3, 1.5], light(c, 0.3), { rot: [0, 0, 20 * k] }); s.ball([0.5 * k, 1.2, -1.9], 0.34, '#1b1230'); }); }); }));

  return { index: index + 1, theme: t, cf, structure, facade, sign, lock, terminal, gates, anims };
}
