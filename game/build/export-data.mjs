// Runs the JS geometry generators (goobers.mjs, map.mjs, bases.mjs, props.mjs) and emits:
//   1. game/src/ReplicatedStorage/Shared/Modules/BaseLayout.luau
//   2. game/src/ReplicatedStorage/Shared/Modules/Rigs.luau
//   3. game/generated/world-spec.json (consumed by build-models.luau)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { CF } from './lib/cframe.mjs';
import { buildGoobers } from './goobers.mjs';
import { buildMap, facing } from './map.mjs';
import { buildBase, buildLevels, PADS, THEMES, BASE_RADIUS, HALF } from './bases.mjs';
import { buildProps } from './props.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..', '..');

const fmt = (n) => {
  const r = Math.round(n * 10000) / 10000;
  return Object.is(r, -0) ? '0' : String(r);
};
const vec3 = (a) => `Vector3.new(${fmt(a[0])}, ${fmt(a[1])}, ${fmt(a[2])})`;

function hexToRgb(hex) {
  const s = hex.startsWith('#') ? hex.slice(1) : hex;
  return [
    parseInt(s.slice(0, 2), 16),
    parseInt(s.slice(2, 4), 16),
    parseInt(s.slice(4, 6), 16),
  ];
}

function packPart(p) {
  const out = {
    shape: p.shape,
    size: p.size.map((n) => +n.toFixed(4)),
    cf: [...p.cf.p.map((n) => +n.toFixed(4)), ...p.cf.r.map((n) => +n.toFixed(5))],
    rgb: hexToRgb(p.color || '#ffffff'),
    mat: p.material || 'SmoothPlastic',
  };
  if (p.name) out.name = p.name;
  if (p.transparency) out.tr = +p.transparency.toFixed(3);
  if (p.reflectance) out.rf = +p.reflectance.toFixed(3);
  if (p.solid === false) out.noCollide = true;
  if (p.query === false) out.noQuery = true;
  if (p.noShadow) out.noShadow = true;
  if (p.bone) out.bone = p.bone;
  if (p.face) out.face = true;
  if (p.blink) out.blink = true;
  if (p.tint) out.tint = p.tint;
  if (p.fountain) out.fountain = true;
  if (p.light) {
    out.light = {
      rgb: hexToRgb(p.light.color || '#ffffff'),
      range: p.light.range ?? 14,
      brightness: p.light.brightness ?? 1,
    };
  }
  if (p.gui) out.gui = p.gui;
  return out;
}

function packCF(cf) {
  return [...cf.p.map((n) => +n.toFixed(4)), ...cf.r.map((n) => +n.toFixed(5))];
}

// 1. Build all geometry
const goobers = buildGoobers();
const map = buildMap();
const levels = buildLevels();
const bases = [];
for (let i = 0; i < 8; i++) bases.push(buildBase(i));
const props = buildProps();

// 2. Write BaseLayout.luau
const baseEntries = bases.map((b, i) => {
  const p = b.cf.p;
  return `\t\t{ Index = ${b.index}, Theme = "${b.theme.id}", Name = "${b.theme.name}", Angle = ${i * 45}, Position = ${vec3(p)} },`;
});
const padEntries = PADS.map(
  (p) => `\t\t{ Position = ${vec3(p.pos)}, Floor = ${fmt(p.floor)}, Level = ${p.level} },`
);

const baseLayoutLuau = `-- Generated from game/build/bases.mjs — real base, spawn and pad coordinates.
return table.freeze({
\tRadius = ${BASE_RADIUS},
\tHalfSize = ${HALF},
\tSpawn = Vector3.new(0, 0.7, -14),
\tOutside = Vector3.new(0, 0.7, -28),
\tBases = table.freeze({
${baseEntries.join('\n')}
\t}),
\tPads = table.freeze({
${padEntries.join('\n')}
\t}),
})
`;

const modulesDir = path.join(ROOT, 'game/src/ReplicatedStorage/Shared/Modules');
fs.mkdirSync(modulesDir, { recursive: true });
fs.writeFileSync(path.join(modulesDir, 'BaseLayout.luau'), baseLayoutLuau);

// 3. Write Rigs.luau (topologically sorted bones for all 20 Goobers)
function sortBones(bonesObj) {
  const names = Object.keys(bonesObj);
  const ordered = [];
  const indexByName = new Map();
  const visiting = new Set();

  function visit(name) {
    if (indexByName.has(name)) return;
    if (visiting.has(name)) return;
    visiting.add(name);
    const b = bonesObj[name];
    if (b.parent && bonesObj[b.parent]) visit(b.parent);
    ordered.push({ name, ...b });
    indexByName.set(name, ordered.length); // 1-based Lua index
  }
  for (const name of names) visit(name);

  return ordered.map((b) => ({
    name: b.name,
    pivot: b.pivot,
    parent: b.parent && indexByName.has(b.parent) ? indexByName.get(b.parent) : 0,
    anims: (b.anims || []).map((a) => [a.k, +(a.a ?? 0).toFixed(4), +(a.s ?? 1).toFixed(4), +(a.p ?? 0).toFixed(4)]),
  }));
}

const rigBlocks = goobers.map((g) => {
  const ordered = sortBones(g.bones);
  const boneLines = ordered.map((b) => {
    const animStr = b.anims
      .map(([k, a, s, p]) => `{ "${k}", ${fmt(a)}, ${fmt(s)}, ${fmt(p)} }`)
      .join(', ');
    return `\t\t\t{ Name = "${b.name}", Pivot = ${vec3(b.pivot)}, Parent = ${b.parent}, Anims = { ${animStr} } },`;
  });
  return `\t${g.id} = {\n\t\tBones = {\n${boneLines.join('\n')}\n\t\t},\n\t},`;
});

const rigsLuau = `-- Generated from game/build/goobers.mjs — bone hierarchies and idle animations for all 20 Goobers.
return {
${rigBlocks.join('\n')}
}
`;
fs.writeFileSync(path.join(modulesDir, 'Rigs.luau'), rigsLuau);

// 4. Prompt points for the 4 interactive plaza shops/shrines
const gap = (i) => 22.5 + i * 45;
const spot = (i, r = 56) => facing(r, gap(i)).mul(CF.at(0, 0.3, 0));
const shopPrompts = {
  UpgradeShop: packCF(spot(0).mul(CF.at(0, 2.8, -4.6))),
  BoostShop: packCF(spot(2).mul(CF.at(0, 2.8, -4.6))),
  CollectionBook: packCF(spot(3, 57).mul(CF.at(0, 2.8, -5.5))),
  RebirthShrine: packCF(spot(4, 57).mul(CF.at(0, 2.8, -6.4))),
};

// 5. Write world-spec.json
const spec = {
  goobers: goobers.map((g) => ({
    id: g.id,
    min: g.min.map((n) => +n.toFixed(4)),
    max: g.max.map((n) => +n.toFixed(4)),
    parts: g.parts.map(packPart),
    fx: (g.fx || []).map((f) => ({
      preset: f.preset,
      at: f.at.map((n) => +n.toFixed(4)),
      rgb: f.color ? hexToRgb(f.color) : null,
    })),
    light: g.light
      ? {
          rgb: hexToRgb(g.light.color || '#ffffff'),
          range: g.light.range ?? 14,
          brightness: g.light.brightness ?? 1.4,
        }
      : null,
  })),
  map: {
    groups: map.groups.map((grp) => ({
      name: grp.name,
      folder: grp.folder,
      parts: grp.parts.map(packPart),
    })),
    belt: map.belt.map(packPart),
    animated: [
      ...map.animated,
      ...bases.flatMap((b) => b.anims),
    ].map((a) => ({
      name: a.name,
      pivot: packCF(a.pivot),
      attrs: a.attrs,
      parts: a.parts.map(packPart),
    })),
    shopPrompts,
  },
  levels: Object.fromEntries(
    Object.entries(levels).map(([k, ps]) => [k, ps.map(packPart)])
  ),
  bases: bases.map((b) => ({
    index: b.index,
    theme: {
      id: b.theme.id,
      name: b.theme.name,
      main: hexToRgb(b.theme.main),
      light: hexToRgb(b.theme.light),
      dark: hexToRgb(b.theme.dark),
      accent: hexToRgb(b.theme.accent),
      floor: hexToRgb(b.theme.floor),
    },
    cf: packCF(b.cf),
    structure: b.structure.map(packPart),
    facade: b.facade.map(packPart),
    sign: b.sign.map(packPart),
    lock: b.lock.map(packPart),
    terminal: b.terminal.map(packPart),
    gates: b.gates.map((g) => ({
      name: g.name,
      hinge: packCF(g.hinge),
      angle: g.angle,
      parts: g.parts.map(packPart),
    })),
  })),
  props: {
    foods: Object.fromEntries(
      Object.entries(props.foods).map(([k, ps]) => [k, ps.map(packPart)])
    ),
    eventRainbow: props.eventRainbow.map(packPart),
    guideArrow: props.guideArrow.map(packPart),
    guideChevron: props.guideChevron.map(packPart),
    hammer: props.hammer.map(packPart),
    rival: props.rival.map(packPart),
    shieldWalls: props.shieldWalls.map(packPart),
  },
};

const genDir = path.join(ROOT, 'game/generated');
fs.mkdirSync(genDir, { recursive: true });
fs.writeFileSync(path.join(genDir, 'world-spec.json'), JSON.stringify(spec));

console.log(
  `Exported BaseLayout.luau (${PADS.length} pads), Rigs.luau (${goobers.length} Goobers), and world-spec.json (${(
    fs.statSync(path.join(genDir, 'world-spec.json')).size / 1024
  ).toFixed(0)} KB)`
);
