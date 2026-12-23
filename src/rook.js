// The rook: a castle tower that got up. Boulder fists, portcullis grin, turret for a hat.
import * as THREE from 'three';
import { loft, part, box, paint, line, joint } from './gfx.js';
import { clip } from './anim.js';
import { reactions } from './reactions.js';
import { Toon, S, C, TAU, waddle } from './toon.js';

const face = T => mood => paint(g => { // cut-out decal laid over the brickwork
  g.clearRect(0, 0, 32, 32);
  for (const s of [-1, 1]) {
    g.save(); g.translate(16 + s * 6.4, 10); g.scale(s, 1);
    if (mood === 'dead') { line(g, 2.4, T.dark, [-3, -3.5], [3, 3.5]); line(g, 2.4, T.dark, [3, -3.5], [-3, 3.5]); }
    else if (mood === 'closed') line(g, 2.4, T.dark, [-3.6, 1], [3.6, 1]);
    else { // arched windows with a light inside
      const sc = mood === 'scared', top = mood === 'angry' ? -1 : -4; if (mood === 'half') { g.beginPath(); g.rect(-6, -0.5, 12, 8); g.clip(); }
      g.fillStyle = T.dark; g.beginPath(); g.moveTo(-4.2, 5.5); g.lineTo(-4.2, top + 1); g.lineTo(0, sc ? -8 : top - 2 + (mood === 'angry' ? 0 : -1)); g.lineTo(4.2, top - (mood === 'angry' ? 3 : -1)); g.lineTo(4.2, 5.5); g.fill();
      g.fillStyle = '#ffe14a'; const r = sc ? 1.3 : 2.1; g.beginPath(); g.ellipse(-0.6, 1.6, r, r * 1.35, 0, 0, 7); g.fill();
    }
    if (mood === 'angry') line(g, 2.6, T.dark, [-5, -1], [5.4, -6.4]);
    g.restore();
  }
  // portcullis mouth
  const open = mood === 'scared' || mood === 'dead', y = 19, h = open ? 11 : 8;
  g.fillStyle = T.dark; g.beginPath(); g.moveTo(8.5, y + h); g.lineTo(8.5, y + 2); g.lineTo(12, y - 0.5); g.lineTo(20, y - 0.5); g.lineTo(23.5, y + 2); g.lineTo(23.5, y + h); g.fill();
  for (const x of [11.6, 16, 20.4]) line(g, 1.7, '#e9e4d8', [x, y + 0.6], [x, y + (open ? 4.5 : h - 1)]);
  if (!open) line(g, 1.5, '#e9e4d8', [9.4, y + 4], [22.6, y + 4]);
});
const bricks = T => paint(g => {
  g.fillStyle = T.stone; g.fillRect(0, 0, 32, 32);
  g.globalAlpha = 0.22; g.strokeStyle = '#3a2a4a'; g.lineWidth = 1.6;
  for (const y of [0.5, 16]) { g.beginPath(); g.moveTo(0, y); g.lineTo(32, y); g.stroke(); }
  for (const [x, y] of [[8, 0], [24, 16]]) { g.beginPath(); g.moveTo(x, y); g.lineTo(x, y + 16); g.stroke(); }
  g.globalAlpha = 0.35; g.fillStyle = '#ffffff'; g.fillRect(10, 2.5, 13, 3); g.fillRect(2, 18.5, 14, 3);
}, 32, 32, true);

const BASE = { handR: [-0.62, 0.42, 0.16], handL: [0.62, 0.42, 0.16], footL: [0.22, 0, 0.06], footR: [-0.22, 0, 0.06] };
const idle = p => { // the turret swivels like a lookout
  const b = C(p * TAU * 2), look = Math.max(-1, Math.min(1, S(p * TAU) * 1.7));
  return { squash: [1 + b * 0.012], headR: [0, look * 38, 0], bodyR: [0, look * 4, 0],
    handR: [-0.62, 0.42 + b * 0.02, 0.16], handL: [0.62, 0.42 + b * 0.02, 0.16] };
};
const smash = clip(1.9, [
  { t: 0, stop: 1, root: 0, squash: 0, bodyR: 0, headR: 0, handR: 0, handL: 0, fistR: [1], fistL: [1], footL: 0, footR: 0, toeL: 0, toeR: 0, body: 0 },
  { t: 0.7, stop: 1, footL: 0, toeL: 0, toeR: 0, body: 0 },
  { t: 0.22, stop: 1, squash: [0.88], bodyR: [10, 0, 0], handR: [-0.62, 0.3, 0.2], handL: [0.62, 0.3, 0.2] },
  { t: 0.5, root: [0, 0.05, -0.05], squash: [1.1], bodyR: [-12, 0, 0], headR: [-8, 0, 0], handR: [-0.4, 1.62, 0.02], handL: [0.4, 1.62, 0.02] },
  { t: 0.76, stop: 1, root: [0, 0.07, -0.08], squash: [1.13], bodyR: [-16, 0, 0], headR: [-10, 0, 0], handR: [-0.36, 1.66, -0.06], handL: [0.36, 1.66, -0.06], fistR: [1.1], fistL: [1.1] },
  { t: 0.84, root: [0, 0.03, 0], body: [0, 0, 0.12], footL: [0.23, 0.14, 0.26], toeL: [-20, 10, 0], squash: [1.02], bodyR: [14, 0, 0], handR: [-0.22, 1.3, 0.62], handL: [0.22, 1.3, 0.62], fistR: [1.4], fistL: [1.4] },
  { t: 0.91, stop: 1, root: [0, 0, 0], body: [0, 0, 0.24], footL: [0.23, 0, 0.4], toeL: [0, 10, 0], toeR: [18, -16, 0], squash: [0.86], bodyR: [34, 0, 0], headR: [6, 0, 0], handR: [-0.2, 0.5, 0.78], handL: [0.2, 0.5, 0.78], fistR: [1.3], fistL: [1.3] },
  { t: 1.0, bodyR: [28, 0, 0], squash: [0.97], handR: [-0.21, 0.6, 0.76], handL: [0.21, 0.6, 0.76] }, { t: 1.12, fistR: [1], fistL: [1] },
  { t: 1.12, stop: 1, bodyR: [32, 0, 0], squash: [0.92], handR: [-0.22, 0.52, 0.76], handL: [0.22, 0.52, 0.76] },
  { t: 1.34, stop: 1, body: [0, 0, 0.23], squash: [0.93], bodyR: [31, 0, 0], footL: [0.23, 0, 0.4], toeR: [18, -16, 0], handR: [-0.22, 0.52, 0.76], handL: [0.22, 0.52, 0.76] },
  { t: 1.58, footL: [0.22, 0.1, 0.2] },
  { t: 1.8, stop: 1, root: 0, body: 0, footL: 0, toeL: 0, toeR: 0, squash: [1], bodyR: 0, headR: 0, handR: 0, handL: 0 },
], { next: 'idle', events: [[0.77, 'whoosh'], [0.85, 'contact'], [0.9, 'slam']] });
const pound = clip(1.9, [
  { t: 0, stop: 1, squash: 0, bodyR: 0, headR: 0, handR: 0, handL: 0 },
  ...[0, 1, 2, 3].map(i => ({ t: 0.25 + i * 0.22, stop: 1, bodyR: [-8, i % 2 ? 10 : -10, 0], headR: [-6, i % 2 ? -14 : 14, 0], squash: [1.03],
    handR: i % 2 ? [-0.26, 0.6, 0.52] : [-0.72, 0.8, 0.25], handL: i % 2 ? [0.72, 0.8, 0.25] : [0.26, 0.6, 0.52] })),
  { t: 1.16, stop: 1, bodyR: [-10, 0, 0], headR: [-10, 0, 0], squash: [1.08], handR: [-0.5, 1.55, 0.05], handL: [0.5, 1.55, 0.05] },
  { t: 1.45, stop: 1, bodyR: [-10, 0, 0], handR: [-0.5, 1.58, 0.05], handL: [0.5, 1.58, 0.05], squash: [1.08] },
  { t: 1.85, stop: 1, squash: [1], bodyR: 0, headR: 0, handR: 0, handL: 0 },
], { next: 'idle', events: [[0.25, 'tap'], [0.47, 'tap'], [0.69, 'tap'], [0.91, 'tap']] });

export class Rook extends Toon {
  static info = { label: 'Rook', height: 1.65, radius: 0.45, range: 0.8 };
  attacks = { smash: { label: 'Fist smash', death: 'flat', freeze: 0.06, shake: 0.12, sfx: 'bonk' } };
  constructor(T) {
    super(T, BASE, {
      idle: { dur: 5, loop: true, fn: idle }, smash, victory: pound,
      walk: { dur: 0.86, loop: true, speed: 0.72 / 0.86, events: [[0.03, 'stomp'], [0.46, 'stomp']],
        fn: waddle({ stride: 0.18, lift: 0.15, roll: 9, width: 0.22, sway: 0.07, bob: 0.05, twist: 10, arms: (w, c) => ({ handR: [-0.62, 0.42, 0.14 + c * 0.2], handL: [0.62, 0.42, 0.14 - c * 0.2] }) }) },
      ...reactions({ mid: 0.75, height: 1.65, depth: 0.42, light: 0.6, shiver: 'bodyR',
        flail: { bodyR: [-12, 0, 0], headR: [-14, 20, 10], handR: [-0.72, 1.1, 0.1], handL: [0.72, 1.1, 0.1], footL: [0.3, -0.02, 0.2], footR: [-0.3, 0.02, 0.24], toeL: [-30, 20, 0], toeR: [-24, -20, 0] },
        sprawl: { bodyR: [0, 0, 0], headR: [0, 24, 0], handR: [-0.85, 0.6, 0.02], handL: [0.85, 0.6, 0.02], footL: [0.3, 0.02, 0.1], footR: [-0.3, 0.02, 0.1], toeL: [-10, 34, 0], toeR: [-10, -34, 0] },
        scared: { bodyR: [-13, 0, 0], headR: [6, 0, 5], handR: [-0.3, 0.72, 0.56], handL: [0.3, 0.72, 0.56], footL: [0.16, 0, 0.12], footR: [-0.16, 0, 0.12], toeL: [0, -12, 0], toeR: [0, 12, 0] },
        ready: { bodyR: [8, -8, 0], headR: [0, 8, 0], handR: [-0.52, 0.62, 0.42], handL: [0.44, 0.72, 0.5] } }),
    }, { mid: 0.75, bodyY: 0.1, neck: 1.12, hem: 0.36 });
    const m = this.m, body = this.bodyJ, head = this.head, stone = m(0xffffff, { map: bricks(T) }), plain = m(T.stone), main = m(T.main), gold = m(T.gold, { double: true });
    this.setFace(face(T)); this.faceMat = m(0xffffff, { map: this.faces.open, cut: 0.5 });
    part(body, loft([[-0.01, 0, 0], [-0.01, 0.44, 0.42], [0.5, 0.375, 0.36], [1.04, 0.36, 0.345]], 10, { tile: [5, 2.4] }), stone);
    part(body, loft([[0.2, 0.426, 0.408], [0.5, 0.388, 0.373], [0.98, 0.374, 0.359]], 10, { face: { y: 0.6, h: 0.35, a: 0.98 }, crop: true }), this.faceMat);
    part(body, loft([[-0.02, 0.45, 0.43], [0.06, 0.5, 0.48], [0.15, 0.42, 0.4]], 10), main);
    part(head, loft([[-0.12, 0.35, 0.335], [0.0, 0.48, 0.465], [0.17, 0.48, 0.465], [0.17, 0, 0]], 10), main);
    part(head, loft([[-0.04, 0.45, 0.435], [0.02, 0.505, 0.49]], 10), gold);
    const block = box(0.22, 0.2, 0.14); block.setIndex([...block.index.array].filter((_, i) => i < 18 || i >= 24)); // no undersides
    for (let i = 0; i < 6; i++) { const a = (i * TAU) / 6 + TAU / 12; part(head, block, plain, S(a) * 0.4, 0.26, C(a) * 0.39, 0, a, 0); }
    part(head, loft([[0.16, 0.024, 0.024], [0.62, 0.024, 0.024]], 3), gold);
    this.flag = joint(head, 0, 0.5, 0); // thin parts are single cards
    const card = new THREE.BufferGeometry(); card.setAttribute('position', new THREE.Float32BufferAttribute([0, -0.12, 0, 0, 0.12, 0, -0.36, 0, 0], 3));
    card.setAttribute('normal', new THREE.Float32BufferAttribute([0, 1, 1, 0, 1, 1, 0, 1, 1], 3)); card.setAttribute('uv', new THREE.Float32BufferAttribute(6, 2)); card.setIndex([0, 1, 2]);
    part(this.flag, card, m(T.main, { double: true }));
    this.arms({ x: 0.36, y: 0.88, a: 0.36, b: 0.36, r: [0.1, 0.09, 0.1], sleeve: plain, hand: stone, fist: loft([[-0.19, 0, 0], [-0.13, 0.16, 0.17], [0.05, 0.2, 0.21], [0.16, 0, 0]], 7, { tile: [2, 2.4] }) });
    this.feet(plain, 1.35);
    this.play('idle', 0);
  }
  secondary() { this.blinkFace(); this.flag.rotation.y = -1.2 + S(this.time * 5) * 0.35; }
}
