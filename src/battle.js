// The fights: who is fighting, contact, reactions, cameras and step-by-step scenes.
// Shared by the chess game (game.js) and the fight viewer (viewer.js), so both show exactly the same moves.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { Screen } from './gfx.js';
import { TILE } from './stage.js';
import { Knight } from './knight.js';
import { Pawn } from './pawn.js';
import { Bishop } from './bishop.js';
import { Rook } from './rook.js';
import { Queen } from './queen.js';
import { King } from './king.js';
import { TEAMS } from './teams.js';
import { contactGap, strikePoints, STRIKE } from './measure.js';
import { Fx, Trail, Shadow, sfx } from './fx.js';

export const PIECES = { pawn: Pawn, knight: Knight, bishop: Bishop, rook: Rook, queen: Queen, king: King };
export const KO = ['knock', 'flat', 'zap', 'launch', 'nail'];
export const V = (x, y, z) => new THREE.Vector3(x, y, z);

export function createBattle(canvas, cine = () => true) {
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false });
renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
const screen = new Screen(renderer), scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(42, 1, 0.1, 200);
const orbit = new OrbitControls(camera, canvas);
orbit.maxPolarAngle = 1.52; orbit.minDistance = 2; orbit.maxDistance = 24; orbit.enableDamping = false;
const fx = new Fx(scene), trail = new Trail(scene);
let A = null, B = null, TARGET = V(0, 0, 0), axis = V(1, 0, 0); // attacker, victim, where the victim stands, direction of the attack
let script = null, freeze = 0, shake = 0, speed = 1, loose = null, shot = null, hit = null;

// ---------------- cast ----------------
function make(kind, team) {
  const p = new PIECES[kind](TEAMS[team]); p.kind = kind; p.side = team; p.info = PIECES[kind].info; p.trail = null;
  p.onEvent = e => onEvent(p, e); scene.add(p.root); p.shadow = new Shadow(scene, p.info.radius * 3); show(p, false); return p;
}
function fresh(p) { // back to a clean idle, whatever happened before
  show(p, true); p.mood = 'open'; p.flash.value = 0; p.speed = 1; p.play('idle', 0); p.lean = p.leanV = p.lastSpeed = 0; p.lastP = null; p.stride = 1; p.inner.position.x = 0;
  if (p.weapon) p.weapon.visible = true; if (p.whiteFlag) p.whiteFlag.visible = false;
}
function stage(a, b, target, dir) { // choose the two fighters and the line they fight along
  if (A) A.trail = null;
  A = a; B = b; TARGET = target.clone(); axis = dir.clone().setY(0).normalize(); if (A) A.trail = trail;
}
function stop() { // abandon whatever is playing
  script = hit = shot = null; freeze = shake = 0; fx.clear(); trail.pts = [];
  if (loose) scene.remove(loose.m); loose = null;
}
const show = (p, on) => { p.root.visible = p.shadow.m.visible = on; };
const foot = p => p.root.getWorldPosition(V()), middle = p => p.tumble.getWorldPosition(V()), chest = p => p.head.getWorldPosition(V());
const forward = p => V(Math.sin(p.root.rotation.y), 0, Math.cos(p.root.rotation.y));
// Distance between the two when a blow lands: walk the attacker in, posed mid-strike, until the weapon meets the target.
const solved = {};
function range(name = Object.keys(A.attacks)[0]) {
  if (!STRIKE[name]) return A.info.range + B.info.radius;
  return solved[A.kind + name + B.kind] ??= (() => {
    const p0 = A.root.position.clone(), y0 = A.root.rotation.y, q0 = B.root.position.clone(), r0 = B.root.rotation.y;
    const c = A.clips[name], t = c.events.find(e => e[1] === 'contact')[0], near = 0.8 * (A.info.radius + B.info.radius);
    A.play(name, 0); A.apply(A.eval(t)); B.play('cower', 0); B.apply(B.eval(0));
    A.root.rotation.y = 0; B.root.position.set(0, 0, 0); B.root.rotation.y = Math.PI;
    let best = near, least = 9;
    for (let d = 2.2; d >= near; d -= 0.02) { A.root.position.set(0, 0, -d); const g = contactGap(A, name, B); if (g < least - 0.005) { least = g; best = d; } if (g <= 0.01) break; }
    A.root.position.copy(p0); A.root.rotation.y = y0; B.root.position.copy(q0); B.root.rotation.y = r0;
    A.play('idle', 0); B.play('idle', 0);
    return Math.max(near, best - 0.07); // and a little further, so it bites
  })();
}


// ---------------- events from the animations ----------------
function onEvent(p, e) {
  if (e === 'contact') return hit?.();
  if (e === 'tapHit' || e === 'bigHit') { if (hit) { const big = e === 'bigHit'; fx.hit(strikeAt('bonk'), big ? 0.9 : 0.6); if (big) fx.dust(foot(B), 9, 0.32, 1.6); sfx(big ? 'slam' : 'bonk'); freeze = big ? 0.12 : 0.06; shake = big ? 0.24 : 0.09; } return; }
  if (e === 'slam') { const q = foot(p).addScaledVector(forward(p), 1.05); fx.dust(q, 12, 0.36, 2.2); shake = 0.3; freeze = 0.07; return sfx('slam'); }
  if (e === 'cast') {
    const target = middle(B).add(V(0, 0.15, 0)), blow = hit; sfx('whoosh');
    return fx.bolt(p.orb.getWorldPosition(V()), target, p.team.magic, () => blow?.());
  }
  if (e === 'stomp') { fx.dust(foot(p), 4, 0.2, 0.8); shake = Math.max(shake, 0.035); return sfx('thud'); }
  if (e === 'twinkle') { const q = middle(p); show(p, false); fx.add('star', q, { life: 0.5, s0: 0.2, s1: 1.5, spin: 3 }); dropLoose(); return sfx('twinkle'); }
  if (e === 'drop') { disarm(p); return sfx('whoosh'); }
  if (e === 'flag') { p.whiteFlag.visible = true; fx.dust(p.whiteFlag.getWorldPosition(V()), 4, 0.2, 0.7); return sfx('hop'); }
  sfx(e === 'tap' ? 'step' : e);
  if (e === 'step') fx.dust(foot(p).addScaledVector(forward(p), -0.34), 2, 0.13, 0.35);
  if (e === 'land') { fx.dust(middle(p).setY(0), 5); shake = Math.max(shake, 0.03); }
  if (e === 'thud') { fx.dust(middle(p).setY(0), 9, 0.34, 1.6); shake = 0.14; }
  if (e === 'poof') { fx.poof(middle(p).setY(Math.max(0.1, middle(p).y))); show(p, false); dropLoose(); }
}
function dropLoose() { if (loose) { fx.dust(loose.m.position.clone().setY(0), 4, 0.3); scene.remove(loose.m); loose = null; } }
function disarm(p) { // knocked out of the hand, tumbles across the board
  if (!p.weapon) return;
  const m = p.weapon.clone(true); p.weapon.updateWorldMatrix(true, false);
  p.weapon.matrixWorld.decompose(m.position, m.quaternion, m.scale); m.scale.setScalar(1);
  scene.add(m); p.weapon.visible = false;
  loose = { m, v: rel(0.75, 0, 1.5).sub(rel(0, 0, 0)).setY(4.6), w: 13, down: false };
}
// where the weapon is touching, nudged toward the camera so the flash is not buried
function strikeAt(name) {
  const c = chest(B), p = STRIKE[name] ? (A.root.updateMatrixWorld(true), strikePoints(A, name).sort((a, b) => a.distanceTo(c) - b.distanceTo(c))[0]) : c;
  p.y = Math.max(0.2, p.y); return p.add(rel(0, 0, 0.32)).sub(TARGET);
}
function land(att) { // the blow connects
  const d = att.death;
  fx.hit(strikeAt(Object.keys(A.attacks).find(k => A.attacks[k] === att)), 1);
  sfx(att.sfx); freeze = att.freeze; shake = att.shake; B.flash.value = 0.75;
  B.mood = d === 'stagger' || d === 'zap' ? 'scared' : 'dead'; B.play(d, 0);
  if (d === 'knock' || d === 'launch') disarm(B);
}

// ---------------- scenes, written as step-by-step scripts ----------------
const wait = s => { let t = 0; return dt => (t += dt) >= s; };
const until = f => () => f();
const heading = d => Math.atan2(d.x, d.z);
// hurry > 1 plays the same walk faster, feet and body together
function* walkTo(p, to, hurry = 1) {
  const from = p.root.position.clone(), d = from.distanceTo(to), v = p.clips.walk.speed; let x = 0;
  if (d < 0.02) return;
  // whole half-strides only, starting and ending with the feet together; stride length absorbs the difference
  const c = p.clips.walk, full = v * c.dur, half = Math.max(1, Math.round((2 * d) / full)); p.stride = d / (half * full / 2);
  const time = half * c.dur / 2, pace = (d / time) * hurry;
  p.play('walk', 0.1); p.t = c.dur * 0.25; p.speed = hurry;
  yield dt => { x = Math.min(d, x + pace * dt); p.root.position.lerpVectors(from, to, x / d); return x >= d - 1e-6; };
  p.speed = 1;
}
function* turn(p, yaw, s, hurry = 1, steps = p === A) {
  const y0 = p.root.rotation.y, dy = Math.atan2(Math.sin(yaw - y0), Math.cos(yaw - y0)); let t = 0;
  if (Math.abs(dy) < 0.02) return;
  if (steps) { p.stride = 0.25; p.play('walk', 0.08); s = p.clips.walk.dur * (Math.abs(dy) > 1 ? 1 : 0.5) / hurry; p.speed = hurry; } // small steps on the spot, never a spin on ice
  yield dt => { t = Math.min(1, t + dt / s); p.root.rotation.y = y0 + dy * t * t * (3 - 2 * t); return t >= 1; };
  p.speed = 1;
}
// duel space: f = along the attack, s = toward the camera (the attacker's right-hand side)
const rel = (f, y, s) => TARGET.clone().addScaledVector(axis, f).add(V(-axis.z * s, y, axis.x * s));
const tall = () => Math.max(A.info.height, B.info.height);
// the viewer's opening: a wide shot of the attacker making its chess move
function* opening(route) {
  const mid = route[0].clone().add(TARGET).multiplyScalar(0.5), far = 2.7 + route[0].distanceTo(TARGET) * 0.95;
  const side = rel(0, 0, 1).sub(TARGET);
  shot = { from: mid.clone().addScaledVector(side, far).addScaledVector(axis, 0.8).setY(2.1), look: mid.clone().setY(0.6), to: mid.clone().addScaledVector(side, far * 0.85).addScaledVector(axis, 0.3).setY(1.7), look2: mid.clone().lerp(TARGET, 0.5).setY(0.65), dur: 3 };
  yield wait(0.5);
  for (const stop of route.slice(1)) {
    yield* walkTo(A, stop); A.mood = 'angry'; yield* turn(A, heading(TARGET.clone().sub(stop)), 0.35);
  }
}
// the fight itself, from one square away to the victory pose. dest: where the winner ends up
function* duel(dest = TARGET) {
  const k = 0.55 + 0.25 * tall(), y = 0.46 * tall(), yaw = heading(axis), end = (f, h, s) => rel(f, h, s).add(dest).sub(TARGET);
  const square = rel(-Math.max(TILE, range()), 0, 0);
  yield* walkTo(A, square); A.play('idle', 0.15); A.mood = 'angry';
  shot = { from: rel(-0.85, 1.35, 5.1 * k), look: rel(-0.85, y, 0), to: rel(-0.8, 1.2, 4.4 * k), look2: rel(-0.8, y, 0), dur: 2.2 };
  yield wait(0.15);
  B.play('alert', 0.05); yield wait(0.15); yield* turn(B, yaw + Math.PI, 0.25);
  yield wait(0.7);
  yield* walkTo(A, rel(-range(), 0, 0)); A.play('idle', 0.12); yield wait(0.1);
  const c = -range() / 2, att = Object.values(A.attacks)[0], name = Object.keys(A.attacks)[0];
  shot = { from: rel(c - 0.7, 0.8, 3.6 * k), look: rel(c, y, 0), to: rel(c - 0.55, 0.75, 3.35 * k), look2: rel(c + 0.05, y, 0), dur: 1.6 };
  hit = () => land(att); A.play(name, 0.1);
  yield wait(0.2); B.mood = 'scared'; B.play('cower', 0.1);
  yield until(() => B.name === att.death && B.t > 0.06);
  const after = {
    knock: () => ({ from: rel(-1.35, 1.5, 4.85 * k), look: rel(0.25, 0.7, 0), to: rel(-0.65, 1.3, 4.7 * k), look2: rel(0.55, 0.5, 0), dur: 1.8 }),
    launch: () => ({ from: rel(-2.4, 0.7, 3.4 * k), look: rel(0, 1.2, 0), to: rel(-2.9, 0.6, 3.5 * k), look2: rel(2.8, 4.3, 0), dur: 1.0 }),
    zap: () => ({ from: rel(-2.2, 1.3, 4.6 * k), look: rel(-0.7, 1, 0), to: rel(-1.1, 0.9, 4.3 * k), look2: rel(-0.5, 1.2, 0), dur: 2 }),
  }[att.death];
  if (after) shot = after();
  else shot = { ...shot, from: camera.position.clone(), look: orbit.target.clone(), to: rel(c + 0.2, 1.7, 3.3 * k), look2: rel(c + 0.25, 0.5, 0), t: 0, dur: 2 };
  yield until(() => B.done && A.name === 'idle'); hit = null; A.mood = 'open'; yield wait(0.15);
  shot = { from: rel(-1.9, 1.4, 4.4 * k), look: rel(-0.4, y, 0), to: rel(-1.3, 1.3, 4.1 * k), look2: rel(0, y, 0), dur: 1.4 };
  yield* walkTo(A, dest);
  shot = { from: end(2.75, 1.05, 2.55).lerp(end(0, 1.05, 0), 1 - k), look: end(0, y + 0.05, 0), to: end(2.25, 0.95, 2.25), look2: end(0, y + 0.15, 0), dur: 2.4 };
  yield* turn(A, yaw - 0.6, 0.25); A.play('idle', 0.12); yield wait(0.12);
  sfx('win'); A.play('victory', 0.1);
  yield until(() => A.name === 'idle'); yield wait(0.4);
  shot = null;
}
function* solo(p, name) {
  const att = p === A && A.attacks[name];
  if (att) { hit = () => land(att); A.mood = 'angry'; }
  if (p === B && KO.includes(name)) { B.mood = name === 'zap' ? 'scared' : 'dead'; if (name === 'knock' || name === 'launch') disarm(B); }
  if (p === B && (name === 'cower' || name === 'stagger')) B.mood = 'scared';
  p.play(name, KO.includes(name) ? 0 : 0.1);
  if (att) { yield until(() => A.name === 'idle'); A.mood = 'open'; }
  if (B.name === 'stagger') { yield until(() => B.name === 'idle'); B.mood = 'open'; }
}
function player(gen) { // a script as a tick function: true once finished
  let waiting = null, done = false;
  return dt => {
    while (!done) {
      if (waiting && !waiting(dt)) return false;
      const r = gen.next(); if (r.done) done = true; else { waiting = r.value; dt = 0; }
    }
    return true;
  };
}
const together = (...gens) => { const all = gens.map(player); return dt => all.map(p => p(dt)).every(Boolean); };
function run(gen) { script = player(gen); }
function runScript(dt) { const now = script; if (now?.(dt) && script === now) script = null; }

// ---------------- frame ----------------
let sparkT = 0, shudder = 1;
function step(real, cast = [A, B]) {
  const held = freeze > 0; freeze -= real;
  const dt = real * speed, act = held ? 0 : dt;
  if (!held) runScript(dt);
  for (const p of cast) p.update(act);
  if (B) {
  B.inner.position.x = held && B.flash.value > 0.1 ? ((shudder = -(shudder || 1)) * 0.035) : 0; // rattles in place while the hit is frozen
  if (!held) B.flash.value = Math.max(0, B.flash.value - dt * 8);
  if (B.name === 'zap' && !B.done && !held) { // crackle while the spell holds
    B.flash.value = Math.max(B.flash.value, Math.sin(B.t * 45) > 0.3 ? 0.4 : 0);
    if ((sparkT += dt) > 0.05) { sparkT = 0; const a = Math.random() * 6.3; fx.add('glow', middle(B).add(V(Math.cos(a) * 0.5, Math.random() - 0.5, Math.sin(a) * 0.5)), { life: 0.4, v: V(0, 1.2, 0), s0: 0.26, s1: 0.05, spin: 7, color: A.team.magic }); }
  }
  }
  if (loose && !held && !loose.down) {
    const s = loose;
    s.v.y -= 11 * dt; s.m.position.addScaledVector(s.v, dt); s.m.rotateX(s.w * dt);
    if (s.m.position.y < 0.06) { s.m.position.y = 0.06; if (s.v.y < -2.5) { s.v.y *= -0.4; s.v.x *= 0.5; s.v.z *= 0.5; s.w *= 0.6; sfx('step'); } else { s.down = true; s.m.rotation.set(Math.PI / 2, 0, 1.1); } }
  }
  scene.updateMatrixWorld(true);
  for (const p of cast) p.shadow.follow(p.tumble, p.mid);
  trail.update(held ? 0 : dt);
  if (shot && cine()) {
    shot.t = Math.min(1, (shot.t ?? 0) + dt / shot.dur); const k = shot.t * shot.t * (3 - 2 * shot.t);
    camera.position.lerpVectors(shot.from, shot.to, k);
    orbit.target.lerpVectors(shot.look, shot.look2, k); camera.lookAt(orbit.target);
  }
  orbit.enabled = !(shot && cine());
  shake = Math.max(0, shake - real * 0.55);
  fx.update(held ? real * 0.35 : dt, camera);
}
const shakeV = V(0, 0, 0);
function draw(w = canvas.clientWidth, h = canvas.clientHeight) {
  // narrow windows widen the lens so the action still fits across
  camera.fov = 2 * Math.atan(Math.tan(0.3665) * Math.max(1, 1.33 / (w / h))) * 180 / Math.PI;
  shakeV.set(Math.random() - 0.5, Math.random() - 0.5, 0).multiplyScalar(shake).applyQuaternion(camera.quaternion);
  camera.position.add(shakeV); screen.render(scene, camera, w, h); camera.position.sub(shakeV);
}
function fit() { renderer.setPixelRatio(Math.min(devicePixelRatio, 2)); renderer.setSize(canvas.clientWidth, canvas.clientHeight, false); }
new ResizeObserver(fit).observe(canvas); fit();


function loop(tick, fps30 = () => true) {
  let last = performance.now(), bank = 0;
  renderer.setAnimationLoop(now => {
    const dt = Math.min(0.1, (now - last) / 1000); last = now;
    if (api.paused) return;
    if (fps30()) { // fixed 30 Hz, like the originals
      bank += dt; if (bank < 1 / 30) return;
      while (bank >= 1 / 30) { tick(1 / 30); bank -= 1 / 30; }
    } else tick(dt);
    draw();
  });
}
const api = {
  paused: false, renderer, screen, scene, camera, orbit, fx, trail,
  make, fresh, show, stage, stop, range, rel, tall, foot, middle, chest, disarm, dropLoose,
  wait, until, heading, walkTo, turn, opening, duel, solo, run, together, step, draw, fit, loop,
  running: () => !!script,
  get A() { return A; }, get B() { return B; }, get axis() { return axis; }, get target() { return TARGET; },
  get shot() { return shot; }, set shot(v) { shot = v; }, set hit(v) { hit = v; }, set speed(v) { speed = v; },
};
return api;
}
