// Cards and ribbons: impact stars, dust, smoke, sword trail, blob shadows. Plus small synth sounds.
import * as THREE from 'three';
import { mat, paint, oval, part } from './gfx.js';

const star = paint(g => {
  const s = (n, R, r, c) => { g.fillStyle = c; g.beginPath(); for (let i = 0; i < n * 2; i++) { const a = (i * Math.PI) / n, k = i % 2 ? r : R * (i % 4 ? 0.72 : 1); g.lineTo(16 + Math.cos(a) * k, 16 + Math.sin(a) * k); } g.fill(); };
  s(8, 15.5, 6, '#ff9a1a'); s(8, 12, 4.6, '#ffe83a'); s(8, 8, 3.4, '#ffffff');
});
const spark = paint(g => { g.fillStyle = '#ffe83a'; g.beginPath(); for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + (i * Math.PI) / 5, k = i % 2 ? 6.5 : 15; g.lineTo(16 + Math.cos(a) * k, 16 + Math.sin(a) * k); } g.fill(); oval(g, 14, 14, 3, 3, '#ffffff'); });
const puff = paint(g => {
  for (const [x, y, r] of [[11, 19, 9], [21, 19, 9], [16, 12, 10]]) oval(g, x, y, r, r, '#cfd3e6');
  for (const [x, y, r] of [[12, 17, 7], [21, 16, 6.5], [17, 10.5, 7.5]]) oval(g, x, y, r, r, '#ffffff');
});
const blob = paint(g => { const r = g.createRadialGradient(16, 16, 5, 16, 16, 15.5); r.addColorStop(0, 'rgba(255,255,255,1)'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, 32, 32); });
const glow = paint(g => { g.fillStyle = '#ffffff'; g.beginPath(); for (let i = 0; i < 8; i++) { const a = (i * Math.PI) / 4, k = i % 2 ? 5 : 15; g.lineTo(16 + Math.cos(a) * k, 16 + Math.sin(a) * k); } g.fill(); });
const TEX = { star, spark, puff, glow };

export class Fx {
  constructor(scene) { this.scene = scene; this.list = []; this.bolts = []; this.geo = new THREE.PlaneGeometry(1, 1); }
  add(kind, pos, o = {}) {
    const m = part(this.scene, this.geo, mat({ map: TEX[kind], cut: 0.5, unlit: true, double: true, color: o.color }));
    m.position.copy(pos);
    this.list.push({ m, t: 0, life: 0.4, v: new THREE.Vector3(), g: 0, s0: 0.3, s1: 0.3, spin: 0, roll: Math.random() * 6, ...o });
  }
  hit(pos, big = 1) {
    this.add('star', pos, { life: 0.1, s0: 0.95 * big, s1: 0.5 * big, roll: 0.3 });
    for (let i = 0; i < 9 * big; i++) {
      const a = Math.random() * 6.3, s = 2 + Math.random() * 3;
      this.add('spark', pos, { life: 0.35 + Math.random() * 0.3, v: new THREE.Vector3(Math.cos(a) * s, 1 + Math.random() * 3.5, Math.sin(a) * s), g: 11, s0: 0.26, s1: 0.06, spin: 9 });
    }
  }
  dust(pos, n = 3, size = 0.22, speed = 0.8) {
    for (let i = 0; i < n; i++) {
      const a = (i / n) * 6.3 + Math.random();
      this.add('puff', pos.clone().add(new THREE.Vector3(0, 0.08, 0)), { life: 0.35 + Math.random() * 0.2, v: new THREE.Vector3(Math.cos(a) * speed, 0.35, Math.sin(a) * speed), s0: size * 0.6, s1: size * 1.3, color: 0xf2e6cf });
    }
  }
  poof(pos) {
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * 6.3, s = 0.7 + Math.random() * 0.9;
      this.add('puff', pos.clone().add(new THREE.Vector3(0, 0.2, 0)), { life: 0.5 + Math.random() * 0.4, v: new THREE.Vector3(Math.cos(a) * s, 0.4 + Math.random() * 1.4, Math.sin(a) * s), s0: 0.65, s1: 0.2, spin: 1 });
    }
    for (let i = 0; i < 5; i++) this.add('spark', pos, { life: 0.8, v: new THREE.Vector3((Math.random() - 0.5) * 2.4, 2.6 + Math.random(), (Math.random() - 0.5) * 2.4), g: 5, s0: 0.24, s1: 0.1, spin: 6 });
  }
  bolt(from, to, color, done) { this.bolts.push({ from: from.clone(), to, t: 0, color, done }); }
  update(dt, camera) {
    this.bolts = this.bolts.filter(b => {
      b.t += dt / 0.2; const p = b.from.clone().lerp(b.to, Math.min(1, b.t));
      this.add('glow', p, { life: 0.12, s0: 0.75, s1: 0.3, color: b.color }); this.add('glow', p, { life: 0.35, s0: 0.3, s1: 0.05, color: b.color, spin: 8 });
      if (b.t >= 1) { b.done(); return false; } return true;
    });
    this.list = this.list.filter(p => {
      p.t += dt; const k = p.t / p.life;
      if (k >= 1) { this.scene.remove(p.m); p.m.material.dispose(); return false; }
      p.v.y -= p.g * dt; p.m.position.addScaledVector(p.v, dt); p.roll += p.spin * dt;
      p.m.scale.setScalar(p.s0 + (p.s1 - p.s0) * k);
      p.m.quaternion.copy(camera.quaternion).multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), p.roll));
      return true;
    });
  }
  clear() { this.list.forEach(p => this.scene.remove(p.m)); this.list = []; this.bolts = []; }
}

export class Trail {
  constructor(scene, max = 40) {
    this.max = max; this.pts = [];
    const g = this.g = new THREE.BufferGeometry(), idx = [];
    g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(max * 6), 3));
    g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(max * 8), 4));
    g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(max * 6).fill(1), 3));
    g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(max * 4), 2));
    for (let i = 0; i < max - 1; i++) idx.push(i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2);
    g.setIndex(idx);
    this.m = part(scene, g, mat({ vcol: true, transparent: true, unlit: true, double: true })); this.m.frustumCulled = false;
  }
  add(a, b) { this.pts.push({ a, b, age: 0 }); if (this.pts.length > this.max) this.pts.shift(); }
  update(dt) {
    this.pts.forEach(p => (p.age += dt)); this.pts = this.pts.filter(p => p.age < 0.17);
    const P = this.g.attributes.position, C = this.g.attributes.color;
    this.pts.forEach((p, i) => {
      const k = 1 - p.age / 0.17;
      P.setXYZ(i * 2, p.a.x, p.a.y, p.a.z); P.setXYZ(i * 2 + 1, p.b.x, p.b.y, p.b.z);
      C.setXYZW(i * 2, 0.45, 0.8, 1, 0); C.setXYZW(i * 2 + 1, 1, 1, 1, k * 0.95);
    });
    P.needsUpdate = C.needsUpdate = true;
    this.g.setDrawRange(0, Math.max(0, this.pts.length - 1) * 6);
  }
}

export class Shadow {
  constructor(scene, size) {
    this.size = size;
    const g = new THREE.PlaneGeometry(1, 1); g.rotateX(-Math.PI / 2);
    this.m = part(scene, g, mat({ color: 0x0a0a28, map: blob, transparent: true, opacity: 0.62, unlit: true, offset: true }));
  }
  follow(obj, mid = 0.6, floor = 0.012) { // directly below, shrinking with height
    const p = obj.getWorldPosition(new THREE.Vector3());
    this.m.position.set(p.x, floor, p.z);
    this.m.scale.setScalar(this.size * Math.max(0.5, 1 - Math.max(0, p.y - mid - 0.03) * 0.5) * Math.min(1, obj.scale.x * 1.2));
  }
}

let ac, noiseBuf; export const audio = { on: true };
export function unlockAudio() { try { ac ??= new AudioContext(); ac.resume(); } catch { /* no audio device */ } }
function tone(type, f0, f1, dur, vol, delay = 0) {
  const t = ac.currentTime + delay, o = ac.createOscillator(), g = ac.createGain();
  o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + dur);
  g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
  o.connect(g).connect(ac.destination); o.start(t); o.stop(t + dur);
}
function noise(f0, f1, dur, vol, q = 1) {
  if (!noiseBuf) { noiseBuf = ac.createBuffer(1, 22050, 22050); const d = noiseBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1; }
  const t = ac.currentTime, s = ac.createBufferSource(), b = ac.createBiquadFilter(), g = ac.createGain();
  s.buffer = noiseBuf; b.type = 'bandpass'; b.Q.value = q; b.frequency.setValueAtTime(f0, t); b.frequency.exponentialRampToValueAtTime(f1, t + dur);
  g.gain.setValueAtTime(0.001, t); g.gain.linearRampToValueAtTime(vol, t + dur * 0.2); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
  s.connect(b).connect(g).connect(ac.destination); s.start(t); s.stop(t + dur);
}
const SFX = {
  step: () => noise(260, 120, 0.09, 0.35), hop: () => tone('square', 260, 620, 0.14, 0.05), land: () => noise(300, 90, 0.13, 0.5),
  whoosh: () => noise(500, 2600, 0.2, 0.5, 2),
  hit: () => { noise(2400, 300, 0.22, 0.9, 0.6); tone('square', 210, 50, 0.22, 0.2); tone('triangle', 1900, 1500, 0.4, 0.12); },
  bonk: () => { noise(700, 150, 0.16, 0.8, 0.7); tone('triangle', 330, 70, 0.2, 0.35); },
  thud: () => { noise(220, 60, 0.25, 0.9); tone('sine', 120, 40, 0.25, 0.5); },
  slam: () => { noise(180, 45, 0.45, 1.2, 0.6); tone('sine', 90, 28, 0.45, 0.7); },
  charge: () => { tone('sawtooth', 180, 900, 0.42, 0.05); tone('sine', 360, 1800, 0.42, 0.08); },
  zap: () => { tone('sawtooth', 1500, 120, 0.3, 0.12); noise(3000, 800, 0.3, 0.4); },
  spin: () => [0, 0.2, 0.4].forEach(d => tone('triangle', 420, 900, 0.16, 0.07, d)),
  twinkle: () => [1760, 2637].forEach((f, i) => tone('sine', f, f, 0.35, 0.12, i * 0.09)),
  poof: () => noise(1400, 240, 0.4, 0.45, 0.6),
  check: () => [660, 660, 880].forEach((f, i) => tone('square', f, f, 0.1, 0.05, i * 0.1)),
  lose: () => [440, 392, 330, 247].forEach((f, i) => tone('triangle', f, f * 0.97, i === 3 ? 0.6 : 0.2, 0.14, i * 0.2)),
  win: () => [392, 523, 659, 784].forEach((f, i) => tone('square', f, f, i === 3 ? 0.4 : 0.13, 0.06, i * 0.11)),
};
export function sfx(name) { if (ac && audio.on && ac.state === 'running') SFX[name]?.(); }

// For the Godot export: the painted effect textures, and any sound rendered to samples.
export const TEXTURES = { ...TEX, blob };
export async function renderSfx(name) {
  const live = ac, off = new OfflineAudioContext(1, 44100 * 1.4, 44100);
  ac = off; SFX[name](); ac = live; return (await off.startRendering()).getChannelData(0);
}
export const SOUNDS = Object.keys(SFX);
