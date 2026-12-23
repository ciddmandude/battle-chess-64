// Exports models, textures, clips, sounds and reference recordings from the browser version for Godot.
import * as THREE from 'three';
import { TEAMS } from '../src/teams.js';
import { PIECES, V } from '../src/battle.js';
import { TEXTURES, SOUNDS, renderSfx } from '../src/fx.js';
import { buildStage } from '../src/stage.js';
const { battle, looks } = window.chess; battle.paused = true;
const post = (f, body) => fetch('http://localhost:5190/' + f, { method: 'POST', body }).then(r => { if (!r.ok) throw Error(f); });
const r5 = x => +x.toFixed(5), arr = a => Array.from(a, r5), hex = c => '#' + c.getHexString();
const names = new Map(); let n = 0;
async function tex(map, name) {
  if (!map) return null; if (names.has(map)) return names.get(map);
  const f = name ?? 'tex' + ++n; names.set(map, f);
  await post(`assets/textures/${f}.png`, await new Promise(k => map.image.toBlob(k, 'image/png'))); return f;
}
function tag(p) {
  const N = { tumble: 'Tumble', inner: 'Inner', bodyJ: 'Body', hips: 'Hips', chest: 'Chest', head: 'Head', footL: 'FootL', footR: 'FootR', tail: 'Tail', weapon: 'Weapon', tipA: 'TipA', tipB: 'TipB', shield: 'Shield', orb: 'Orb', whiteFlag: 'WhiteFlag', flag: 'Pennant' };
  for (const k in N) if (p[k]?.isObject3D) p[k].name = N[k];
  for (const [k, a] of [['armR', ['ArmR', 'ForeR', 'HandR']], ['armL', ['ArmL', 'ForeL', 'HandL']], ['legR', ['LegR', 'ShinR', 'FootR']], ['legL', ['LegL', 'ShinL', 'FootL']]]) if (p[k]) ['upper', 'lower', 'end'].forEach((e, i) => (p[k][e].name = a[i]));
  p.curls?.forEach((c, i) => (c.name = i ? 'CurlL' : 'CurlR'));
  let i = 0; p.root.traverse(o => { if (o.isMesh && o.material === p.faceMat && !o.name) o.name = 'Face'; if (!o.name) o.name = 'Part' + ++i; });
}
async function tree(root, label) {
  const meshes = [], mats = [], gi = new Map(), mi = new Map();
  const geo = g => { if (!gi.has(g)) { gi.set(g, meshes.length); const ix = g.index ? [...g.index.array] : [...Array(g.attributes.position.count).keys()];
    meshes.push({ p: arr(g.attributes.position.array), n: arr(g.attributes.normal.array), u: arr(g.attributes.uv.array), i: ix }); } return gi.get(g); };
  const mtl = async m => { if (!mi.has(m)) { mi.set(m, mats.length); const u = m.uniforms, e = {}; mats.push(e);
    Object.assign(e, { color: hex(u.uColor.value), map: await tex(u.uMap.value, names.get(u.uMap.value) ?? `${label}_${mats.length}`), repeat: u.uMap.value?.wrapS === THREE.RepeatWrapping, cut: u.uCut.value, unlit: u.uUnlit.value, opacity: u.uOpacity.value,
      double: m.side === THREE.DoubleSide, transparent: m.transparent, sky: u.uFogRange.value.x > 500 }); } return mi.get(m); };
  const walk = async o => { const e = { name: o.name, pos: arr(o.position.toArray()), quat: arr(o.quaternion.toArray()), scale: arr(o.scale.toArray()), kids: [] };
    if (o.isMesh) { e.mesh = geo(o.geometry); e.mat = await mtl(o.material); } if (!o.visible) e.hidden = true;
    for (const c of o.children) e.kids.push(await walk(c)); return e; };
  const t = await walk(root); return { tree: t, meshes, mats };
}
const actors = {}, get = (k, t) => (actors[k + t] ??= battle.make(k, t));
const NAMED = ['Head', 'HandR', 'HandL', 'FootL', 'FootR', 'Weapon', 'Body', 'Chest'];

export async function models() {
  for (const t in TEAMS) for (const k in PIECES) {
    const p = get(k, t); battle.fresh(p); tag(p); const faces = {};
    for (const m in p.faces) faces[m] = await tex(p.faces[m], `${k}_${t}_face_${m}`);
    p.mood = 'open'; p.faceMat.uniforms.uMap.value = p.faces.open; p.apply(p.base); p.root.position.set(0, 0, 0); p.root.rotation.y = 0;
    await post(`data/raw/${k}_${t}.json`, JSON.stringify({ ...(await tree(p.root, `${k}_${t}`)), faces }));
  }
  const s = new THREE.Scene(), trees = buildStage(s); trees.forEach((m, i) => (m.name = 'Tree' + i)); let i = 0; s.traverse(o => { if (!o.name) o.name = 'Part' + ++i; });
  await post('data/raw/stage.json', JSON.stringify(await tree(s, 'stage')));
  for (const k in TEXTURES) await tex(TEXTURES[k], 'fx_' + k);
  for (const k of ['move', 'take', 'hover']) await tex(looks[k].uniforms.uMap.value, 'mark_' + k);
}
export async function clips() {
  const clean = c => Object.fromEntries(Object.entries(c).filter(([k, v]) => typeof v !== 'function' && k !== 'tracks').map(([k, v]) => [k, v]));
  for (const k in PIECES) { const p = get(k, 'blue'); 
    const row = o => '{ ' + Object.entries(o).map(([a, b]) => JSON.stringify(a) + ': ' + JSON.stringify(b)).join(', ') + ' }';
    const body = Object.entries(p.clips).map(([n, c]) => { const { keys, ...rest } = clean(c); return `    "${n}": { ` + Object.entries(rest).map(([a, b]) => `"${a}": ${JSON.stringify(b)}`).concat(keys ? ['"keys": [\n      ' + keys.map(row).join(',\n      ') + '\n    ]'] : []).join(', ') + ' }'; }).join(',\n');
    const j = l => l && { a: l.a, b: l.b };
    await post(`data/${k}.json`, `{\n  "info": ${JSON.stringify(PIECES[k].info)},\n  "attacks": ${JSON.stringify(p.attacks)},\n  "rig": ${JSON.stringify({ mid: p.mid, bodyY: p.bodyY, hem: p.hem, footK: p.footK, arm: j(p.armR), leg: j(p.legR) })},\n  "base": ${row(p.base)},\n  "poses": ${JSON.stringify({ scared: p.clips.cower.fn(0, 0), ready: p.clips.guard.fn(0, 0) })},\n  "clips": {\n${body}\n  }\n}\n`);
  }
  await post('data/teams.json', JSON.stringify(TEAMS, null, 2));
}
export async function sounds() {
  for (const s of SOUNDS) { let d = await renderSfx(s), e = d.length; while (e > 2000 && Math.abs(d[e - 1]) < 0.0006) e--; d = d.subarray(0, e);
    const b = new DataView(new ArrayBuffer(44 + d.length * 2)), w = (o, t) => [...t].forEach((c, i) => b.setUint8(o + i, c.charCodeAt(0)));
    w(0, 'RIFF'); b.setUint32(4, 36 + d.length * 2, true); w(8, 'WAVEfmt '); b.setUint32(16, 16, true); b.setUint16(20, 1, true); b.setUint16(22, 1, true); b.setUint32(24, 44100, true); b.setUint32(28, 88200, true); b.setUint16(32, 2, true); b.setUint16(34, 16, true); w(36, 'data'); b.setUint32(40, d.length * 2, true);
    d.forEach((v, i) => b.setInt16(44 + i * 2, Math.max(-1, Math.min(1, v)) * 32767, true)); await post(`assets/sounds/${s}.wav`, b.buffer); }
}
export async function reference() { // what the Godot version must reproduce
  const ranges = {}, poses = {}, fights = {}, q = V();
  for (const k in PIECES) {
    const p = get(k, 'blue'); tag(p); p.root.position.set(0, 0, 0); p.root.rotation.y = 0; battle.fresh(p); poses[k] = {};
    for (const c in p.clips) { p.play(c, 0); poses[k][c] = [0, 0.09, 0.21, 0.34, 0.47, 0.6, 0.77, 0.93].map(f => { const t = f * p.clips[c].dur; p.stride = 0.8; p.apply(p.eval(t, 1)); p.root.updateMatrixWorld(true);
      const o = {}; p.root.traverse(j => { if (NAMED.includes(j.name)) o[j.name] = [...arr(j.localToWorld(q.set(0, 0, 0)).toArray()), ...arr(j.localToWorld(q.set(0.1, 0.2, 0.3)).toArray())]; }); return { t: r5(t), o }; }); }
    p.stride = 1;
  }
  const target = V(0.85, 0, 0.85), dir = V(1, 0, 0);
  for (const a in PIECES) for (const v in PIECES) {
    const A = get(a, 'blue'), B = get(v, 'red'); battle.stop(); battle.stage(A, B, target, dir); for (const nm in A.attacks) ranges[`${a} ${nm} ${v}`] = r5(battle.range(nm));
    battle.fresh(A); battle.fresh(B); battle.stop(); A.root.position.copy(target).addScaledVector(dir, -3.4); A.root.rotation.y = Math.PI / 2; B.root.position.copy(target); B.root.rotation.y = 0;
    battle.run(battle.duel()); const rec = []; let i = 0;
    while (battle.running() && i < 900) { battle.step(1 / 30, [A, B]); if (i++ % 6 === 0) rec.push([A.name, B.name, ...arr(battle.chest(A).toArray()), ...arr(battle.chest(B).toArray()), ...arr(battle.camera.position.toArray())]); }
    fights[`${a} ${v}`] = { steps: i, rec }; battle.show(A, false); battle.show(B, false); battle.stop();
  }
  await post('data/ranges.json', JSON.stringify(ranges, null, 1)); await post('tests/poses.json', JSON.stringify(poses)); await post('tests/fights.json', JSON.stringify(fights));
  return Object.entries(fights).map(([k, f]) => k + ' ' + f.steps).join(', ');
}
