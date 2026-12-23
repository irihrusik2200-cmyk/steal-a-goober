#!/usr/bin/env node
// Full build pipeline for Steal_A_Goober.rbxlx:
//   1. Export BaseLayout.luau, Rigs.luau, and world-spec.json from JS 3D generators
//   2. Serialize canonical .rbxmx model packages via Lune (@lune/roblox)
//   3. Assemble Steal_A_Goober.rbxlx via Rojo (default.project.json)
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..', '..');

function findBin(name) {
  for (const dir of ['/tmp/tools/bin', process.env.PATH?.split(':') || []].flat()) {
    if (!dir) continue;
    const candidate = path.join(dir, name);
    if (fs.existsSync(candidate)) return candidate;
  }
  return name;
}

const lune = findBin('lune');
const rojo = findBin('rojo');

console.log('[1/3] Running geometry & rig exporter...');
execFileSync(process.execPath, [path.join(__dirname, 'export-data.mjs')], { cwd: ROOT, stdio: 'inherit' });

console.log('[2/3] Building .rbxmx model packages with Lune...');
execFileSync(lune, ['run', 'game/build/build-models.luau'], { cwd: ROOT, stdio: 'inherit' });

console.log('[3/3] Building Steal_A_Goober.rbxlx with Rojo...');
const outPath = path.join(ROOT, 'Steal_A_Goober.rbxlx');
execFileSync(rojo, ['build', 'default.project.json', '-o', outPath], { cwd: ROOT, stdio: 'inherit' });

const stat = fs.statSync(outPath);
console.log(`Done! Steal_A_Goober.rbxlx (${(stat.size / (1024 * 1024)).toFixed(2)} MB)`);
