// Fight viewer: any piece against any other, one move at a time. For checking and tuning animations.
import { triangles, world } from './gfx.js';
import { buildStage, at } from './stage.js';
import { TEAMS } from './teams.js';
import { audit } from './audit.js';
import { motion, contactGap } from './measure.js';
import { unlockAudio, audio } from './fx.js';
import { createBattle, PIECES, V } from './battle.js';

const $ = id => document.getElementById(id), canvas = $('view'), game = {};
const battle = createBattle(canvas, () => $('cine').checked);
const { renderer, screen, scene, camera, orbit, show, fresh, range, rel, tall, run, solo, draw, fit } = battle;
buildStage(scene);
const EAST = Math.PI / 2, TARGET = at(4, 3);
const pick = { a: 'knight', v: 'pawn', red: false };
let A, B, army = null; // attacker, victim, and the full set when shown
const made = {}, get = (kind, team, slot) => (made[kind + team + slot] ??= battle.make(kind, team)); // built once, then reused

// Each piece arrives by its own chess move. The last leg is the direction of the duel.
const ROUTES = { pawn: [[3, 2]], knight: [[3, 1], [3, 3]], bishop: [[2, 1]], rook: [[1, 3]], queen: [[6, 1]], king: [[3, 4]] };
const routeOf = kind => ROUTES[kind].map(([f, r]) => at(f, r));
function reset(dir) {
  battle.stop(); army?.forEach(p => show(p, false)); army = null;
  if (A) { show(A, false); show(B, false); }
  A = get(pick.a, pick.red ? 'red' : 'blue', 'a'); B = get(pick.v, pick.red ? 'blue' : 'red', 'v');
  const route = routeOf(pick.a);
  battle.stage(A, B, TARGET, dir ?? TARGET.clone().sub(route.at(-1)));
  fresh(A); fresh(B);
  A.root.position.copy(route[0]); A.root.rotation.y = battle.heading((route[1] ?? TARGET).clone().sub(route[0]));
  B.root.position.copy(TARGET); B.root.rotation.y = battle.heading(battle.axis) + Math.PI + 0.9;
  game.A = A; game.B = B;
}
function placeDuel(name) { // both in position, for trying single moves
  reset(V(1, 0, 0));
  A.root.position.copy(rel(-range(name), 0, 0)); A.root.rotation.y = EAST; B.root.rotation.y = -EAST;
}
function* fight() { yield* battle.opening(routeOf(A.kind)); yield* battle.duel(); homeCamera(); }
function fullSet() {
  reset(); show(A, false); show(B, false); army = [];
  const back = ['rook', 'knight', 'bishop', 'queen', 'king', 'bishop', 'knight', 'rook'];
  for (const [team, r0, r1, yaw] of [['blue', 0, 1, 0], ['red', 7, 6, Math.PI]]) for (let f = 0; f < 8; f++) {
    // seen from Blue, files run right to left, so the queens stand on file 4 here
    for (const [kind, r] of [[back[7 - f], r0], ['pawn', r1]]) {
      const p = get(kind, team, 'set' + f + r); show(p, true); p.root.position.copy(at(f, r)); p.root.rotation.y = yaw; p.play('idle', 0); p.t = Math.random() * p.clip.dur; army.push(p);
    }
  }
  camera.position.set(-13, 8.6, 0); orbit.target.set(-0.6, 0, 0); orbit.update();
}
function homeCamera() { const m = A.root.position.clone().lerp(TARGET, 0.5); camera.position.copy(m).add(rel(-1.2, 2.5, 5.4)).sub(TARGET); orbit.target.copy(m).setY(0.6); orbit.update(); }
function duelCamera() { const k = 0.55 + 0.25 * tall(); camera.position.copy(rel(-range() / 2 - 1, 1.5, 4.9 * k)); orbit.target.copy(rel(-range() / 2, 0.42 * tall(), 0)); orbit.update(); }

const step = dt => battle.step(dt, army ?? [A, B]);
battle.loop(step, () => $('fps').checked);

// ---------------- controls ----------------
addEventListener('pointerdown', unlockAudio); addEventListener('keydown', unlockAudio);
$('fight').onclick = () => { reset(); run(fight()); };
$('reset').onclick = () => { reset(); homeCamera(); };
$('set').onclick = fullSet;
const move = (slot, name) => () => { placeDuel(slot === 'a' && A.attacks[name] ? name : undefined); duelCamera(); run(solo(slot === 'a' ? A : B, name)); };
function buttons(row, list) {
  $(row).replaceChildren(...list.map(([label, fn]) => { const b = document.createElement('button'); b.textContent = label; b.onclick = fn; return b; }));
}
function cast() {
  pick.a = $('att').value; pick.v = $('vic').value; pick.red = $('side').value === 'red';
  reset(); homeCamera();
  buttons('kb', [['Idle', 'idle'], ['Walk', 'walk'], ...Object.entries(A.attacks).map(([n, a]) => [a.label, n]), ['Victory', 'victory']].map(([l, n]) => [l, move('a', n)]));
}
for (const id of ['att', 'vic']) for (const k in PIECES) $(id).add(new Option(PIECES[k].info.label, k));
$('att').value = pick.a; $('vic').value = pick.v;
for (const id of ['att', 'vic', 'side']) $(id).onchange = cast;
buttons('pb', [['Alert', 'alert'], ['Cower', 'cower'], ['Stagger', 'stagger'], ['Knocked out', 'knock'], ['Flattened', 'flat'], ['Zapped', 'zap'], ['Launched', 'launch'], ['Hammered', 'nail']].map(([l, n]) => [l, move('v', n)]));
$('speed').oninput = e => (battle.speed = +e.target.value);
$('res').onchange = e => { screen.lines = +e.target.value; world.uDither.value = e.target.value === '0' ? 0 : 1; };
$('snd').onchange = e => (audio.on = e.target.checked);
cast();

const PIECES_ATTACKS = k => get(k, 'blue', 'audit').attacks;
// Debug: game.sheet(...) lays out frames of a move as one picture for checking poses.
Object.assign(game, {
  battle, camera, step, draw, reset, placeDuel, scene, triangles, rel, PIECES, get, TEAMS, pick,
  pair(a, v, red = false) { pick.a = a; pick.v = v; pick.red = red; reset(); },
  motion: () => Object.keys(PIECES).flatMap(k => { const p = get(k, 'blue', 'audit'); return motion(p, ['idle', 'walk', ...Object.keys(p.attacks), 'victory', 'alert', 'guard', 'cower', 'stagger']); }),
  // distance between weapon and target at the moment each blow is scored
  contacts() {
    const out = {}; battle.paused = true;
    for (const a in PIECES) for (const n of Object.keys(PIECES_ATTACKS(a))) { if (n === 'cast') continue; out[a + ' ' + n] = Object.keys(PIECES).map(v => {
      game.pair(a, v); placeDuel(n); let g = null; B.play('cower', 0); B.update(0.4); battle.hit = () => { g ??= contactGap(A, n, B); }; A.play(n, 0);
      for (let t = 0; t < 2.5 && g === null; t += 1 / 60) step(1 / 60); return v + ' ' + g; }).join(', '); }
    battle.paused = false; reset(); return out;
  },
  audit: () => ['blue', 'red'].flatMap(t => Object.keys(PIECES).map(k => audit(get(k, t, 'audit')))),
  fight() { reset(); run(fight()); }, running: battle.running,
  sheet({ a = pick.a, v = pick.v, red = false, name, who = 'a', times, from, look, cols = 4, w = 320, h = 240, whole = false, lines = 240, rows = null }) {
    battle.paused = true; const old = screen.lines; screen.lines = lines;
    rows ??= [{ a, v, red, name, who, times, from, look, whole }];
    const n = rows.reduce((s, r) => s + r.times.length, 0);
    const c = document.createElement('canvas'); c.id = 'sheet'; c.width = cols * w; c.height = Math.ceil(n / cols) * h; const g = c.getContext('2d');
    renderer.setPixelRatio(1); renderer.setSize(w, h, false); let i = 0;
    for (const r of rows) {
      game.pair(r.a ?? a, r.v ?? v, r.red ?? red);
      if (r.whole) run(fight()); else { placeDuel(A.attacks[r.name] ? r.name : undefined); duelCamera(); run(solo((r.who ?? 'a') === 'a' ? A : B, r.name)); }
      if (r.alone) (r.who === 'v' ? A : B).root.scale.setScalar(0.001);
      let t = 0;
      for (const T of r.times) {
        while (t < T - 1e-6) { step(1 / 60); t += 1 / 60; }
        if (r.from) { camera.position.copy(rel(...r.from)); camera.lookAt(rel(...r.look)); camera.updateMatrixWorld(); }
        draw(w, h); const x = (i % cols) * w, y = Math.floor(i / cols) * h; i++;
        g.drawImage(canvas, x, y); g.fillStyle = '#000'; g.font = '14px sans-serif'; g.fillText(`${r.a ?? a} ${T.toFixed(2)}`, x + 6, y + 16);
      }
      A.root.scale.setScalar(1); B.root.scale.setScalar(1);
    }
    $('sheet')?.remove(); document.body.append(c); screen.lines = old; fit();
  },
  close() { $('sheet')?.remove(); battle.paused = false; reset(); homeCamera(); },
});
window.game = game;
