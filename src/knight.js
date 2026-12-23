// The knight: a stout horse in blue enamel armour. Rigid overlapping parts, no skinning.
import * as THREE from 'three';
import { mat, loft, ball, box, part, joint, paint, oval, line } from './gfx.js';
import { reactions } from './reactions.js';
import { footLift } from './toon.js';
import { Actor, clip, setRot, reach, aimY, aimZ, eulerQ, vec } from './anim.js';

const face = (T, mood) => paint(g => {
  g.fillStyle = T.coat; g.fillRect(0, 0, 32, 32);
  g.fillStyle = T.mane; g.beginPath(); g.moveTo(14, 0); g.lineTo(18, 0); g.lineTo(19.5, 32); g.lineTo(12.5, 32); g.fill(); // blaze
  for (const s of [-1, 1]) {
    g.save(); g.translate(16 + s * 6.6, 16); g.scale(s * 0.8, 1);
    if (mood === 'closed') line(g, 1.8, '#3a1d10', [-3.4, 2], [0, 4], [3.4, 2]);
    else if (mood === 'dead') { line(g, 2.2, '#ffffff', [-3.4, -3], [3.4, 4]); line(g, 2.2, '#ffffff', [3.4, -3], [-3.4, 4]); }
    else if (mood === 'scared') { oval(g, 0, 0, 5, 9, '#ffffff'); oval(g, -1, 1, 1.5, 2.4, '#1b1430'); line(g, 1.8, T.brow, [-3, -11.5], [4, -10]); }
    else {
      oval(g, 0, 1, 4.6, 8, '#ffffff'); oval(g, -0.8, 2, 3, 6, '#1b1430'); oval(g, 0.3, -1, 1.1, 1.8, '#ffffff');
      if (mood === 'angry') {
        g.fillStyle = T.coat; g.beginPath(); g.moveTo(-6, -8); g.lineTo(7, -8); g.lineTo(7, -6.5); g.lineTo(-6, -0.5); g.fill();
        line(g, 2.6, T.brow, [-4.6, -1], [5, -6]);
      } else if (mood === 'half') { g.fillStyle = T.coat; g.fillRect(-6, -8, 12, 9); line(g, 1.8, '#1b1430', [-4.4, 1], [0, 1.6], [4.4, 1]); line(g, 1.8, T.brow, [-3.5, -7.5], [1, -9], [4.5, -7]); }
      else line(g, 1.8, T.brow, [-3.5, -9], [1, -10.5], [4.5, -8.5]);
    }
    g.restore();
  }
});
const nose = T => paint(g => {
  g.fillStyle = T.mane; g.fillRect(0, 0, 32, 32);
  oval(g, 10, 13, 2.2, 3.4, '#6b2c26', 0.3); oval(g, 22, 13, 2.2, 3.4, '#6b2c26', -0.3);
  line(g, 1.3, '#6b2c26', [9, 23], [16, 25.5], [23, 23]);
});
const crest = T => paint(g => {
  g.fillStyle = T.main; g.fillRect(0, 0, 32, 32);
  g.strokeStyle = '#ffc21f'; g.lineWidth = 5; g.beginPath(); g.arc(16, 14, 7, 2.35, 0.8); g.stroke();
  line(g, 5, '#ffc21f', [11, 19], [11.5, 24]); line(g, 5, '#ffc21f', [21, 19], [20.5, 24]);
  oval(g, 25, 6, 4, 3, 'rgba(255,255,255,.35)', 0.6);
});

const ARM = [0.23, 0.22], LEG = [0.2, 0.2];

// ---------------- poses ----------------
// Chest space: the knight's right (sword) side is -x, forward is +z.
const BASE = {
  hips: [0, 0, 0], hipsR: [0, -8, 0], chestR: [3, -6, 0], headR: [0, 14, 0],
  handR: [-0.45, 0.04, 0.2], blade: [-0.3, 0.9, 0.22],
  handL: [0.42, 0.08, 0.24], shield: [0.35, 0, 1],
  footL: [0.18, 0, 0.09], footR: [-0.2, 0, -0.08], toeL: [0, 12, 0], toeR: [0, -22, 0],
  fistR: [1], fistL: [1],
};
const S = Math.sin, C = Math.cos, TAU = Math.PI * 2;

const idle = p => {
  const b = S(p * TAU * 2), w = S(p * TAU);
  // signature habit: an impatient toss of the head once per loop
  const q = Math.max(0, 1 - Math.abs(p - 0.7) / 0.11), toss = q * q * (3 - 2 * q) * (S((p - 0.7) * 60) * 0.35 + 1);
  return {
    hips: [w * 0.012, -0.018 + b * 0.012, 0], chestR: [3 - b * 1.6, -6 + w * 2, 0],
    headR: [b * 1.5 - toss * 20, 14 - toss * 10, toss * 9],
    handR: [-0.45, 0.04 + b * 0.012, 0.2], blade: [-0.3 + w * 0.03, 0.9, 0.22 + b * 0.03],
    handL: [0.42, 0.08 + b * 0.014, 0.24],
  };
};
const walk = (p, t, who) => {
  const k = who?.stride ?? 1;
  const foot = q => {
    q -= Math.floor(q);
    if (q < 0.5) return [(0.2 - q * 0.8) * k, 0, q < 0.08 ? -14 * (1 - q / 0.08) : q > 0.4 ? (q - 0.4) * 260 : 0];
    const u = (q - 0.5) * 2, e = u * u * (3 - 2 * u);
    return [(-0.2 + 0.4 * e) * k, 0.13 * S(u * Math.PI), 26 * (1 - u) * (1 - u) - 18 * u * u];
  };
  const l = foot(p), r = foot(p + 0.5), sw = C(p * TAU);
  return {
    hips: [S(p * TAU) * 0.03, -0.035 - C(p * TAU * 2) * 0.026, 0.02],
    hipsR: [4, -sw * 9, S(p * TAU) * 3], chestR: [3, sw * 15, -S(p * TAU) * 3],
    headR: [-5 + C(p * TAU * 2 + 0.6) * 3.5, -sw * 6, 0],
    footL: [0.15, l[1], l[0]], footR: [-0.15, r[1], r[0]], toeL: [l[2], 4, 0], toeR: [r[2], -4, 0],
    handR: [-0.44, 0.04 + 0.02 * C(p * TAU * 2), 0.16 + sw * 0.12], blade: [-0.32, 0.9, 0.12 + sw * 0.16],
    handL: [0.42, 0.08, 0.18 - sw * 0.12], shield: [0.7, 0, 1],
  };
};

const slash = clip(1.45, [
  { t: 0, stop: 1, hips: 0, hipsR: 0, chestR: 0, headR: 0, handR: 0, blade: 0, handL: 0, shield: 0, footL: 0, footR: 0, toeL: 0, root: 0 },
  { t: 0.16, hips: [0, -0.05, -0.03], handR: [-0.54, 0.2, 0.06], blade: [-0.5, 0.85, -0.1] },
  // wind-up: whole body coils to the sword side, eyes stay on the target
  { t: 0.36, hips: [-0.04, -0.07, -0.09], hipsR: [0, -24, 0], chestR: [-6, -44, -5], headR: [4, 62, 4],
    handR: [-0.52, 0.46, -0.06], blade: [-0.35, 0.62, -0.75], handL: [0.36, 0.2, 0.32], shield: [0.3, 0, 1] },
  { t: 0.52, stop: 1, hips: [-0.04, -0.085, -0.11], hipsR: [0, -27, 0], chestR: [-8, -50, -7], headR: [5, 70, 5],
    handR: [-0.5, 0.5, -0.1], blade: [-0.25, 0.5, -0.9], footL: 0, toeL: 0 },
  // strike: hips lead, chest follows, blade last
  { t: 0.57, footL: [0.17, 0.09, 0.26], toeL: [-22, 6, 0], hips: [-0.01, -0.05, 0.04], hipsR: [3, -4, 0], chestR: [2, -26, -3], headR: [4, 32, 0],
    handR: [-0.47, 0.38, 0.2], blade: [-0.75, 0.55, 0.1] },
  { t: 0.625, hips: [0.02, -0.07, 0.17], hipsR: [6, 14, 0], chestR: [9, 6, 4], headR: [2, -16, 0],
    handR: [-0.24, 0.24, 0.38], blade: [-0.3, 0.22, 1], handL: [0.44, 0.1, 0.1] },
  { t: 0.66, stop: 1, footL: [0.17, 0, 0.42], toeL: [0, 6, 0] },
  { t: 0.68, hips: [0.03, -0.1, 0.23], hipsR: [8, 24, 0], chestR: [13, 32, 7], headR: [-6, -44, 0],
    handR: [0.05, 0.1, 0.38], blade: [0.75, -0.12, 0.7] },
  { t: 0.78, hips: [0.035, -0.12, 0.25], hipsR: [8, 28, 0], chestR: [14, 44, 9], headR: [-9, -56, 0],
    handR: [0.14, 0.03, 0.33], blade: [1, -0.32, 0.1], handL: [0.46, 0.04, -0.04], shield: [1, 0, 0.7] },
  { t: 0.96, stop: 1, hips: [0.035, -0.115, 0.245], hipsR: [8, 29, 0], chestR: [13, 46, 9], headR: [-9, -60, 0],
    handR: [0.14, 0.02, 0.32], blade: [1, -0.34, 0.02], footL: [0.17, 0, 0.42], toeL: [0, 6, 0] },
  { t: 1.18, hips: [0, -0.05, 0.1], handR: [-0.24, 0.02, 0.36], blade: [-0.05, 0.6, 0.8], footL: [0.18, 0.06, 0.22] },
  { t: 1.4, stop: 1, hips: 0, hipsR: 0, chestR: 0, headR: 0, handR: 0, blade: 0, handL: 0, shield: 0, footL: 0, toeL: 0 },
], { trail: [[0.53, 0.8]], next: 'idle', events: [[0.53, 'whoosh'], [0.625, 'contact'], [0.68, 'step']] });

const punch = clip(1.15, [
  { t: 0, stop: 1, hips: 0, hipsR: 0, chestR: 0, headR: 0, handL: 0, shield: 0, handR: 0, blade: 0, footL: 0, toeL: 0, fistL: [1] },
  { t: 0.22, hips: [0.04, -0.07, -0.08], hipsR: [0, 16, 0], chestR: [-3, 36, 4], headR: [3, -46, 0],
    handL: [0.46, 0.2, -0.06], shield: [0.7, 0.1, 0.8], handR: [-0.42, 0.2, 0.3], blade: [-0.4, 0.9, 0.2] },
  { t: 0.36, stop: 1, hips: [0.05, -0.09, -0.11], hipsR: [0, 20, 0], chestR: [-5, 42, 5], headR: [4, -54, 0],
    handL: [0.45, 0.22, -0.12], shield: [0.6, 0.1, 0.9], footL: 0, toeL: 0, fistL: [1] },
  { t: 0.36, stop: 1, root: [0, 0, 0] },
  { t: 0.41, root: [0, 0.05, 0.2], footL: [0.16, 0.08, 0.26], toeL: [-20, 4, 0], chestR: [2, 10, 0], headR: [2, -14, 0] },
  { t: 0.46, stop: 1, root: [0, 0, 0.38], hips: [-0.02, -0.08, 0.2], hipsR: [6, -18, 0], chestR: [9, -38, -5], headR: [-3, 48, 0],
    handL: [0.2, 0.26, 0.45], shield: [0.5, 0.05, 0.8], handR: [-0.5, 0.06, -0.06], blade: [-0.6, 0.7, -0.4],
    footL: [0.16, 0, 0.4], toeL: [0, 4, 0], fistL: [1.7] },
  { t: 0.54, fistL: [1.35] }, { t: 0.62, fistL: [1] },
  { t: 0.7, stop: 1, root: [0, 0, 0.38], hips: [-0.02, -0.075, 0.18], hipsR: [5, -16, 0], chestR: [8, -34, -4], headR: [-3, 44, 0],
    handL: [0.22, 0.24, 0.43], footL: [0.16, 0, 0.4] },
  { t: 0.9, root: [0, 0.09, 0.18], footL: [0.18, 0.05, 0.22] },
  { t: 1.1, stop: 1, root: [0, 0, 0], hips: 0, hipsR: 0, chestR: 0, headR: 0, handL: 0, shield: 0, handR: 0, blade: 0, footL: 0, toeL: 0 },
], { next: 'idle', events: [[0.37, 'whoosh'], [0.46, 'contact'], [0.47, 'step']] });

const victory = clip(2.1, [
  { t: 0, stop: 1, root: 0, hips: 0, chestR: 0, headR: 0, handR: 0, blade: 0, handL: 0, footL: 0, footR: 0, toeL: 0, toeR: 0, hipsR: 0 },
  { t: 0.2, stop: 1, root: [0, 0, 0], hips: [0, -0.13, 0], chestR: [16, -6, 0], headR: [10, 6, 0], handR: [-0.4, -0.02, 0.3], blade: [-0.3, 0.5, 0.8], footL: 0, footR: 0 },
  { t: 0.42, root: [0, 0.34, 0], hips: [0, 0.03, 0], chestR: [-8, 0, 0], headR: [-14, 4, 0], handR: [-0.46, 0.6, 0.1], blade: [-0.25, 1, 0.05],
    handL: [0.56, 0.2, 0.05], footL: [0.2, 0.08, -0.1], footR: [-0.2, 0.04, 0.02], toeL: [40, 8, 0], toeR: [30, -10, 0] },
  { t: 0.64, stop: 1, root: [0, 0, 0], hips: [0, -0.1, 0], chestR: [4, 0, 0], headR: [6, 4, 0], footL: [0.22, 0, 0.06], footR: [-0.22, 0, -0.05], toeL: [0, 20, 0], toeR: [0, -24, 0] },
  { t: 0.84, stop: 1, hips: [0, 0, 0], hipsR: [0, 0, 0], chestR: [-9, -4, 3], headR: [-12, 6, 0], handR: [-0.45, 0.62, 0.1], blade: [-0.18, 1, 0.08], handL: [0.44, -0.02, 0.12] },
  { t: 1.1, headR: [-18, 8, 8] }, { t: 1.24, headR: [-8, 4, -6] }, { t: 1.38, headR: [-16, 6, 5] },
  { t: 1.6, stop: 1, hips: [0, 0, 0], hipsR: [0, 0, 0], chestR: [-9, -4, 3], headR: [-12, 6, 0], handR: [-0.45, 0.62, 0.1], blade: [-0.18, 1, 0.08] },
  { t: 2.05, stop: 1, hips: 0, hipsR: 0, chestR: 0, headR: 0, handR: 0, blade: 0, handL: 0, footL: 0, footR: 0, toeL: 0, toeR: 0 },
], { next: 'idle', events: [[0.22, 'hop'], [0.64, 'land']] });

const REACT = reactions({
  mid: 0.75, height: 1.6, depth: 0.27,
  flail: { hipsR: [0, 0, 0], chestR: [-14, 0, 0], headR: [-20, 0, 8], handR: [-0.5, 0.5, 0.12], blade: [-0.8, 0.8, 0.1], handL: [0.52, 0.5, 0.1], shield: [0.8, 0.2, 0.5], footL: [0.24, 0.1, 0.24], footR: [-0.24, 0.06, 0.2], toeL: [-30, 20, 0], toeR: [-24, -20, 0] },
  sprawl: { hipsR: [0, 0, 0], chestR: [0, 0, 0], headR: [-6, 0, 10], handR: [-0.62, 0.34, 0], blade: [-1, 0.3, 0], handL: [0.62, 0.34, 0], shield: [0.2, 0, 1], footL: [0.26, 0.02, 0.05], footR: [-0.26, 0.02, 0.05], toeL: [-10, 34, 0], toeR: [-10, -34, 0] },
  scared: { hips: [0, -0.06, -0.06], hipsR: [-6, 0, 0], chestR: [-14, 0, 0], headR: [6, 0, 0], handR: [-0.4, 0.2, 0.22], blade: [-0.7, 0.7, -0.2], handL: [0.12, 0.36, 0.42], shield: [0.05, 0.1, 1], footL: [0.12, 0, 0.1], footR: [-0.12, 0, 0.06], toeL: [0, -10, 0], toeR: [0, 10, 0] },
  ready: { hips: [0, -0.05, 0.02], hipsR: [2, -12, 0], chestR: [6, -12, 0], headR: [-4, 24, 0], handR: [-0.42, 0.14, 0.2], blade: [-0.25, 0.7, 0.6], handL: [0.3, 0.16, 0.36], shield: [0.35, 0, 1] },
  shiver: 'chestR',
});

export class Knight extends Actor {
  static info = { label: 'Knight', height: 1.75, radius: 0.36, range: 0.97 };
  attacks = { slash: { label: 'Sword', death: 'knock', freeze: 0.13, shake: 0.2, sfx: 'hit' }, punch: { label: 'Shield punch', death: 'stagger', freeze: 0.09, shake: 0.1, sfx: 'bonk' } };
  constructor(T) {
    super(BASE, {
      ...REACT,
      idle: { dur: 4.2, loop: true, fn: idle },
      // one cycle covers 0.8 units; events mark each footfall
      walk: { dur: 0.62, loop: true, fn: walk, speed: 0.8 / 0.62, events: [[0.02, 'step'], [0.33, 'step']] },
      slash, punch, victory,
    }, 0.75);
    this.team = T;
    const m = (color, o) => mat({ color, flash: this.flash, ...o });
    const blue = m(T.main), navy = m(T.deep), coat = m(T.coat), gold = m(T.gold), white = m(T.mane),
      steel = m(0xdbe2f2), boot = m(T.leather);
    this.faces = Object.fromEntries(['open', 'half', 'closed', 'angry', 'scared', 'dead'].map(k => [k, face(T, k)]));

    const body = this.body = joint(this.inner);
    const hips = this.hips = joint(body, 0, 0.5, 0);
    part(hips, loft([[-0.15, 0, 0], [-0.14, 0.27, 0.23], [0.12, 0.21, 0.18]], 8), navy);
    const chest = this.chest = joint(hips, 0, 0.07, 0);
    part(chest, loft([[-0.02, 0.21, 0.17], [0.17, 0.31, 0.24, 0, 0.01], [0.33, 0.26, 0.2], [0.44, 0, 0]], 8), blue);
    part(chest, loft([[-0.03, 0.25, 0.21], [0.04, 0.265, 0.215]], 8), gold);

    // head
    const head = this.head = joint(chest, 0, 0.38, 0);
    this.faceMat = m(0xffffff, { map: this.faces.open });
    part(head, loft([[0, 0, 0], [0.04, 0.17, 0.16], [0.16, 0.27, 0.25], [0.32, 0.3, 0.28], [0.46, 0.27, 0.25]], 10,
      { face: { y: 0.355, h: 0.17, a: 1.5 } }), this.faceMat);
    part(head, loft([[0.08, 0.2, 0.165, 0, 0.17], [0.3, 0.145, 0.125, 0, 0.125], [0.48, 0.13, 0.11, 0, 0.08]], 8, { axis: 'z' }), coat);
    const nz = loft([[0.42, 0.135, 0.115, 0, 0.09], [0.54, 0.17, 0.14, 0, 0.055], [0.64, 0.13, 0.1, 0, 0.05], [0.67, 0, 0, 0, 0.05]], 8, { axis: 'z' });
    const np = nz.attributes.position, nu = nz.attributes.uv; // nostrils: project straight from the front
    for (let i = 0; i < np.count; i++) nu.setXY(i, 0.5 + np.getX(i) / 0.36, 0.5 + (np.getY(i) - 0.055) / 0.3);
    part(head, nz, m(0xffffff, { map: nose(T) }));
    part(head, loft([[0.43, 0.325, 0.305], [0.52, 0.3, 0.28], [0.62, 0.18, 0.17], [0.66, 0, 0]], 8), blue, 0, 0, -0.02);
    part(head, loft([[0.41, 0.33, 0.31], [0.475, 0.345, 0.325]], 8), gold, 0, 0, -0.02);
    part(head, loft([[0.1, 0.2, 0.07], [0.45, 0.285, 0.1]], 8), blue, 0, 0, -0.2);
    for (const s of [-1, 1]) {
      part(head, loft([[0, 0.085, 0.055], [0.3, 0, 0]], 5), coat, s * 0.17, 0.55, 0.03, 0.15, 0, -s * 0.28);
    }
    this.mane = [];
    [[0.3, 0.6, 0.16, 0.2], [0.02, 0.7, 0.18, 0.23], [-0.24, 0.6, 0.18, 0.22], [-0.36, 0.33, 0.18, 0.24]].forEach(([z, y, a, b], i) =>
      this.mane.push(part(head, ball(0.08, a, b, 5, 3), white, 0, y, z * 0.85, [0.5, 0, -0.7, -1.3, -1.7][i])));

    // tail, swings on a spring
    this.tail = joint(hips, 0, 0.02, -0.18);
    part(this.tail, loft([[-0.42, 0, 0], [-0.3, 0.09, 0.08], [-0.12, 0.08, 0.07], [0.03, 0.04, 0.04]], 5), white);
    this.tailA = [0.6, 0]; this.tailV = [0, 0]; this.last = new THREE.Vector3(); this.lastYaw = 0;

    // limbs: six-sided tubes, ends pushed past the pivots; only the end that shows is capped
    const tube = (len, r0, r1, cap) => loft([...(cap ? [[-len - r1 * 0.7, 0, 0]] : []), [-len, r1, r1], [r0 * 0.45, r0, r0]], 6);
    const limb = (parent, x, y, [a, b], r, m1, m2) => {
      const upper = joint(parent, x, y, 0), lower = joint(upper, 0, -a, 0), end = joint(lower, 0, -b, 0);
      part(upper, tube(a, r[0], r[1], true), m1); part(lower, tube(b, r[1], r[2]), m2);
      return { upper, lower, end, a, b };
    };
    this.armR = limb(chest, -0.31, 0.29, ARM, [0.09, 0.08, 0.085], navy, steel);
    this.armL = limb(chest, 0.31, 0.29, ARM, [0.09, 0.08, 0.085], navy, steel);
    for (const a of [this.armR, this.armL]) {
      part(a.upper, loft([[-0.1, 0.165, 0.165], [0.05, 0.145, 0.145], [0.13, 0, 0]], 7), blue);
      part(a.upper, loft([[-0.12, 0.18, 0.18], [-0.055, 0.175, 0.175]], 7), gold);
      part(a.end, ball(0.14, 0.13, 0.15, 6, 3), white);
    }
    this.legR = limb(hips, -0.13, -0.03, LEG, [0.115, 0.1, 0.09], navy, steel);
    this.legL = limb(hips, 0.13, -0.03, LEG, [0.115, 0.1, 0.09], navy, steel);
    for (const l of [this.legR, this.legL])
      part(l.end, loft([[-0.16, 0, 0, 0, -0.05], [-0.11, 0.12, 0.09, 0, -0.03], [0.06, 0.145, 0.105, 0, -0.02], [0.22, 0.14, 0.07, 0, -0.055], [0.33, 0, 0, 0, -0.09]], 6, { axis: 'z' }), boot);

    // sword: grip runs along the fist's +Y, edge along Z
    const sword = this.weapon = joint(this.armR.end);
    part(sword, loft([[0.2, 0.03, 0.085], [0.86, 0.026, 0.075], [1.04, 0, 0]], 4, { flat: true }), steel);
    part(sword, box(0.085, 0.075, 0.34), gold, 0, 0.17, 0);
    part(sword, loft([[-0.2, 0.034, 0.034], [0.16, 0.034, 0.034]], 4), boot);
    part(sword, ball(0.07, 0.07, 0.07, 5, 2), gold, 0, -0.2, 0);
    this.tipA = joint(sword, 0, 0.42, 0); this.tipB = joint(sword, 0, 1.03, 0);

    // shield
    const sh = joint(this.armL.end, 0, 0, 0.1);
    const outline = k => [[-0.36, 0, 0], [-0.2, 0.17 * k, 1], [0.05, 0.27 * k, 1], [0.25, 0.27 * k, 1]];
    const plate = (k, z0, depth) => {
      const s = new THREE.Shape(), o = outline(k);
      s.moveTo(0, -0.36 * k); s.lineTo(o[1][1], -0.2 * k); s.lineTo(o[2][1], 0.03); s.lineTo(o[3][1], 0.25 * k);
      s.lineTo(0, 0.29 * k); s.lineTo(-o[3][1], 0.25 * k); s.lineTo(-o[2][1], 0.03); s.lineTo(-o[1][1], -0.2 * k); s.closePath();
      const g = depth ? new THREE.ExtrudeGeometry(s, { depth, bevelEnabled: false }) : new THREE.ShapeGeometry(s); g.translate(0, 0, z0);
      const p = g.attributes.position, u = g.attributes.uv;
      for (let i = 0; i < p.count; i++) u.setXY(i, 0.5 + p.getX(i) / 0.6, 0.54 + p.getY(i) / 0.6);
      return g;
    };
    part(sh, plate(1.05, 0, 0.055), gold); part(sh, plate(0.88, 0.062, 0), m(0xffffff, { map: crest(T) })); // the crest is a painted card on the front
    this.shield = sh;
    this.play('idle', 0);
  }

  apply(p) {
    this.applyShared(p);
    this.hips.position.set(p.hips[0], 0.5 + p.hips[1], p.hips[2]);
    setRot(this.hips, p.hipsR); setRot(this.chest, p.chestR); setRot(this.head, p.headR);
    reach(this.armR, vec(p.handR), new THREE.Vector3(-0.7, -0.5, -0.6), fore => aimY(vec(p.blade), fore.add(new THREE.Vector3(0, -0.2, 0.15))));
    reach(this.armL, vec(p.handL), new THREE.Vector3(0.8, -0.6, -0.4), aimZ(vec(p.shield)));
    const inv = this.hips.quaternion.clone().invert();
    for (const [leg, f, r, s] of [[this.legL, p.footL, p.toeL, 1], [this.legR, p.footR, p.toeR, -1]]) {
      const ankle = new THREE.Vector3(f[0], f[1] + 0.135 + footLift(r[0], 0.25, 0.1), f[2]).sub(this.hips.position).applyQuaternion(inv);
      reach(leg, ankle, new THREE.Vector3(s * 0.25, 0, 1).applyQuaternion(inv), inv.clone().multiply(eulerQ(r)));
    }
    this.armR.end.scale.setScalar(p.fistR[0]); this.armL.end.scale.setScalar(p.fistL[0]);
  }

  secondary(dt) {
    this.blinkFace();
    // tail lags behind movement and turning
    if (dt <= 0) return;
    this.root.updateMatrixWorld(true);
    const now = this.hips.getWorldPosition(new THREE.Vector3());
    const v = now.clone().sub(this.last).divideScalar(dt); if (v.length() > 8) v.set(0, 0, 0);
    this.last.copy(now);
    const yaw = this.root.rotation.y + this.hips.rotation.y;
    const spin = Math.max(-9, Math.min(9, (yaw - this.lastYaw) / dt)); this.lastYaw = yaw;
    v.applyAxisAngle(new THREE.Vector3(0, 1, 0), -yaw);
    const goal = [0.5 + Math.max(-0.4, Math.min(0.9, v.z * 0.28 - v.y * 0.3)), Math.max(-0.8, Math.min(0.8, spin * 0.12 + S(this.time * 2.4) * 0.12))];
    for (let i = 0; i < 2; i++) {
      this.tailV[i] += ((goal[i] - this.tailA[i]) * 120 - this.tailV[i] * 11) * dt;
      this.tailA[i] += this.tailV[i] * dt;
    }
    this.tail.rotation.set(this.tailA[0], 0, this.tailA[1]);
  }
}
