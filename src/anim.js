// Animation core. A pose is a set of named channels (positions, directions, or degrees).
// Hands and feet are placed by target and the limbs solved to reach them, so feet stay planted.
import * as THREE from 'three';
const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);
const D = Math.PI / 180;

// keys: [{ t, stop?, channel: [..], ... }]. Channels may skip keys. stop = come to rest there.
export function clip(dur, keys, opts = {}) { return { dur, keys, ...opts }; }

function bake(c, base) {
  const tracks = {};
  for (const k of c.keys) for (const n in k) if (n !== 't' && n !== 'stop') {
    tracks[n] ??= []; tracks[n].push({ t: k.t, v: k[n] === 0 ? base[n] : k[n], stop: k.stop });
  }
  for (const n in tracks) if (tracks[n][0].t > 0) tracks[n].unshift({ t: 0, v: base[n], stop: true });
  return tracks;
}
function sample(tr, t) {
  const L = tr.length - 1;
  if (t <= tr[0].t) return tr[0].v;
  if (t >= tr[L].t) return tr[L].v;
  let i = 0; while (t > tr[i + 1].t) i++;
  const a = tr[i], b = tr[i + 1], h = b.t - a.t, u = (t - a.t) / h;
  const slope = (j, c) => j <= 0 || j >= L || tr[j].stop ? 0
    : (tr[j + 1].v[c] - tr[j - 1].v[c]) / (tr[j + 1].t - tr[j - 1].t);
  const u2 = u * u, u3 = u2 * u;
  return a.v.map((_, c) => (2 * u3 - 3 * u2 + 1) * a.v[c] + (u3 - 2 * u2 + u) * h * slope(i, c)
    + (3 * u2 - 2 * u3) * b.v[c] + (u3 - u2) * h * slope(i + 1, c));
}

const HITS = new Set(['contact', 'tapHit', 'bigHit', 'slam']);
export class Actor {
  constructor(base, clips, mid = 0.6) {
    this.root = new THREE.Group(); this.mid = mid;
    // tumble pivots about the middle of the body, so knock-backs spin properly
    this.tumble = new THREE.Group(); this.inner = new THREE.Group();
    this.root.add(this.tumble); this.tumble.add(this.inner);
    this.mood = 'open'; this.blink = Math.random() * 3;
    base = { root: [0, 0, 0], tumble: [0, 0, 0], squash: [1], size: [1], ...base };
    this.base = base; this.clips = clips; this.flash = { value: 0 };
    this.t = 0; this.name = null; this.pose = base; this.fade = 1; this.speed = 1; this.time = 0;
    this.onEvent = () => {};
  }
  play(name, fade = 0.15) {
    // blend from the current pose, but never unwind whole spins
    this.from = { ...this.pose, tumble: this.pose.tumble.map(d => d - 360 * Math.round(d / 360)) };
    this.fade = fade > 0 ? 0 : 1; this.fadeDur = fade;
    this.name = name; this.clip = this.clips[name]; this.t = 0; this.done = false;
    if (this.clip.keys) this.clip.tracks ??= bake(this.clip, this.base);
    return this;
  }
  eval(t, fade = this.fade) {
    const c = this.clip, out = { ...this.base };
    if (c.fn) Object.assign(out, c.fn(t / c.dur, t, this));
    else for (const n in c.tracks) out[n] = sample(c.tracks[n], t);
    if (fade < 1) {
      const k = fade * fade * (3 - 2 * fade);
      for (const n in out) out[n] = out[n].map((v, i) => this.from[n][i] + (v - this.from[n][i]) * k);
    }
    return out;
  }
  // whole-body channels every piece shares
  applyShared(p) {
    this.tumble.position.set(p.root[0], p.root[1] + this.mid, p.root[2]);
    setRot(this.tumble, p.tumble); this.tumble.scale.setScalar(Math.max(0.01, p.size[0]));
    const q = p.squash[0], w = Math.min(1.45, 1 / Math.sqrt(q));
    // upright: squash toward the floor. on its back: squash along the depth of the body
    const lying = Math.abs(p.tumble[0]) > 200 && Math.abs(Math.sin(p.tumble[0] * D)) > 0.7;
    lying ? this.inner.scale.set(w, w, q) : this.inner.scale.set(w, q, w);
    this.inner.position.y = lying ? -this.mid * w : -this.mid;
  }
  trailPoint() {
    if (!this.trail || !this.tipA) return; this.root.updateMatrixWorld(true);
    this.trail.add(this.tipA.getWorldPosition(new THREE.Vector3()), this.tipB.getWorldPosition(new THREE.Vector3()));
  }
  // body lags when the piece starts, tips and settles when it stops
  sway(dt) {
    if (dt <= 0) return;
    const p = this.root.position, y = this.root.rotation.y, last = this.lastP ?? p.clone();
    let v = ((p.x - last.x) * Math.sin(y) + (p.z - last.z) * Math.cos(y)) / dt; if (Math.abs(v) > 5) v = 0;
    this.lastP = p.clone();
    this.leanV = (this.leanV ?? 0) - (v - (this.lastSpeed ?? 0)) * 0.85; this.lastSpeed = v;
    this.lean = this.lean ?? 0;
    for (let i = 0; i < 2; i++) { this.leanV += (-this.lean * 130 - this.leanV * 9) * dt / 2; this.lean += this.leanV * dt / 2; }
    const j = this.chest ?? this.bodyJ; j.rotation.x += this.lean; this.head.rotation.x -= this.lean * 0.5;
  }
  blinkFace() { // quick double: half, closed, half, open, half, closed, half, then open; about every two seconds
    const f = Math.floor(((this.time + this.blink) % 2.13) * 30), lid = this.mood === 'open' && ['half', 'closed', 'half', 'open', 'half', 'closed', 'half'][f];
    this.faceMat.uniforms.uMap.value = this.faces[lid || this.mood] ?? this.faces.open;
  }
  secondary() { this.blinkFace(); }
  update(dt) {
    if (!this.clip) return;
    dt *= this.speed; this.time += dt;
    const t0 = this.t, c = this.clip; let t1 = t0 + dt;
    this.fade = Math.min(1, this.fade + dt / (this.fadeDur || 1));
    // blows land on their exact pose: stop this frame at the moment of contact
    const blow = !c.loop && c.events?.find(([t, e]) => HITS.has(e) && t > t0 + 1e-6 && t < t1); if (blow) t1 = blow[0];
    const due = (a, b) => (c.events ?? []).filter(([t]) => t > a + 1e-6 && t <= b + 1e-6).map(e => e[1]);
    let events;
    if (c.loop) { events = due(t0, Math.min(t1, c.dur)); if (t1 >= c.dur) { t1 %= c.dur; events.push(...due(0, t1)); } }
    else { events = due(t0, t1); if (t1 >= c.dur) { t1 = c.dur; this.done = true; } }
    // sub-steps give the weapon trail a smooth arc even at 30 fps
    const inTrail = t => c.trail?.some(([a, b]) => t > a && t < b), sub = c.trail ? 5 : 1;
    if (sub > 1) for (let i = 1; i < sub; i++) {
      const t = t0 + ((t1 - t0) * i) / sub;
      if (inTrail(t)) { this.apply(this.eval(t)); this.trailPoint?.(); }
    }
    this.t = t1; this.pose = this.eval(t1); this.apply(this.pose); this.secondary?.(dt);
    if (inTrail(t1)) this.trailPoint();
    this.sway(dt);
    events.forEach(e => this.onEvent(e));
    if (this.clip !== c) return;
    if (this.done && c.next) this.play(c.next, c.nextFade ?? 0.2);
  }
}

export const setRot = (o, r) => o.rotation.set(r[0] * D, r[1] * D, r[2] * D, 'YXZ');
export const eulerQ = r => new THREE.Quaternion().setFromEuler(new THREE.Euler(r[0] * D, r[1] * D, r[2] * D, 'YXZ'));

const _m = new THREE.Matrix4();
// quaternion with local `y` along dir and local z as near `hint` as possible
export function aimY(dir, hint) {
  const y = dir.clone().normalize(), z = hint.clone().addScaledVector(y, -hint.dot(y));
  if (z.lengthSq() < 1e-6) z.set(y.y, -y.x, 0.01).addScaledVector(y, 0);
  z.normalize(); const x = V().crossVectors(y, z).normalize(); z.crossVectors(x, y);
  return new THREE.Quaternion().setFromRotationMatrix(_m.makeBasis(x, y, z));
}
export function aimZ(dir, up = V(0, 1, 0)) {
  const z = dir.clone().normalize(), x = V().crossVectors(up, z).normalize(), y = V().crossVectors(z, x);
  return new THREE.Quaternion().setFromRotationMatrix(_m.makeBasis(x, y, z));
}
// Two-bone reach. limb = {upper, lower, end, a, b}; bones hang along -Y. All in the parent's space.
export const reachLog = { on: false, max: 0 };
export function reach(limb, target, pole, endQ) {
  const s = limb.upper.position, d = target.clone().sub(s);
  if (reachLog.on) reachLog.max = Math.max(reachLog.max, d.length() - limb.a - limb.b);
  // ease into full stretch, so elbows and knees never snap straight
  const full = limb.a + limb.b, soft = full * 0.9; let len = d.length();
  if (len > soft) len = full - (full - soft) * Math.exp((soft - len) / (full - soft));
  len = Math.min(Math.max(len, Math.abs(limb.a - limb.b) + 0.02), full - 0.002);
  d.normalize();
  const bend = pole.clone().addScaledVector(d, -pole.dot(d)).normalize();
  const c = (limb.a ** 2 + len ** 2 - limb.b ** 2) / (2 * limb.a * len);
  const u = d.clone().multiplyScalar(c).addScaledVector(bend, Math.sqrt(Math.max(0, 1 - c * c)));
  const l = d.clone().multiplyScalar(len).addScaledVector(u, -limb.a).normalize();
  const qu = aimY(u.negate(), bend), qlDir = l.clone(), ql = aimY(l.negate(), bend);
  limb.upper.quaternion.copy(qu);
  limb.lower.quaternion.copy(qu.clone().invert().multiply(ql));
  if (typeof endQ === 'function') endQ = endQ(qlDir);
  if (endQ) limb.end.quaternion.copy(ql.invert().multiply(endQ));
}
export const vec = a => V(a[0], a[1], a[2]);
