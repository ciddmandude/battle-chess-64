// The king: an egg in an ermine coat with a crown a size too large and a very heavy mace.
import * as THREE from 'three';
import { loft, ball, part, joint, crown, paint, sheen } from './gfx.js';
import { clip } from './anim.js';
import { reactions } from './reactions.js';
import { Toon, humanFace, S, C, TAU, waddle } from './toon.js';

const shine = T => paint(g => { g.fillStyle = T.gold; g.fillRect(0, 0, 32, 32); sheen(g, '#ffffff', T.leather, 21, 11, 7); });

const BASE = { handR: [-0.56, 0.5, 0.18], grip: [-0.25, 1, 0.15], handL: [0.54, 0.46, 0.18], footL: [0.19, 0, 0.08], footR: [-0.19, 0, 0.08] };
const idle = p => { // breathes with the whole belly, then pats it
  const b = S(p * TAU * 2), pat = p > 0.55 && p < 0.85 ? S(((p - 0.55) / 0.3) * Math.PI) : 0, tap = pat * Math.abs(S(p * TAU * 7));
  return { squash: [1 - b * 0.014], bodyR: [-2 - pat * 3, 4, b * 0.8], headR: [pat * 8, 4 + S(p * TAU) * 9, 0], handR: [-0.56, 0.5 + b * 0.012, 0.18],
    handL: [0.54 - pat * 0.36, 0.46 + pat * 0.03, 0.18 + pat * 0.28 + tap * 0.1] };
};
const up = (t, k) => ({ t, stop: 1, root: [0, 0.04 * k, -0.02], squash: [1 + 0.04 * k], bodyR: [-7 * k, -10, 0], headR: [-2, 10, 0], handR: [-0.36, 1.0 + 0.12 * k, 0.12 - 0.06 * k], grip: [-0.05, 1, -0.3 - 0.25 * k] });
const bonk = clip(2.5, [
  { t: 0, stop: 1, root: 0, squash: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0, footL: 0, footR: 0 },
  up(0.32, 1),
  { t: 0.42, stop: 1, root: [0, 0, 0.05], squash: [0.97], bodyR: [10, 10, 0], headR: [0, -8, 0], handR: [-0.2, 1.02, 0.5], grip: [0, 0.42, 1] },
  { t: 0.49, handR: [-0.22, 1.08, 0.44], grip: [0, 0.6, 0.9], bodyR: [4, 6, 0] },
  up(0.65, 0.8),
  { t: 0.78, stop: 1, root: [0, 0, 0.07], squash: [0.95], bodyR: [14, 10, 0], headR: [2, -8, 0], handR: [-0.2, 0.86, 0.54], grip: [0, 0.1, 1] },
  // the last one gets a run-up
  { t: 1.0, stop: 1, root: [0, 0, -0.02], squash: [0.86], bodyR: [-4, -14, 0], headR: [-2, 14, 0], handR: [-0.42, 0.9, 0.1], grip: [-0.1, 1, -0.4], footL: 0, footR: 0 },
  { t: 1.2, root: [0, 0.4, 0], squash: [1.13], bodyR: [-17, -14, 0], headR: [-6, 14, 0], handR: [-0.32, 1.22, -0.02], grip: [0, 0.75, -0.9], footL: [0.22, 0, 0], footR: [-0.22, 0.02, 0.12] },
  { t: 1.32, root: [0, 0.38, 0.05], squash: [1.14], bodyR: [-19, -15, 0], handR: [-0.32, 1.24, -0.05], grip: [0, 0.68, -0.95] },
  { t: 1.42, stop: 1, root: [0, 0, 0.12], squash: [0.82], bodyR: [24, 10, 0], headR: [4, -8, 0], handR: [-0.2, 0.86, 0.58], grip: [0, -0.3, 1], footL: 0, footR: 0 },
  { t: 1.52, squash: [0.99], bodyR: [19, 10, 0] }, { t: 1.62, stop: 1, squash: [0.93] },
  { t: 1.86, stop: 1, root: [0, 0, 0.12], squash: [0.94], bodyR: [22, 10, 0], headR: [4, -8, 0], handR: [-0.2, 0.8, 0.58], grip: [0, -0.28, 1], handL: 0 },
  { t: 2.12, root: [0, 0.05, 0.06] },
  { t: 2.4, stop: 1, root: 0, squash: [1], bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0 },
], { next: 'idle', trail: [[0.33, 0.43], [0.67, 0.79], [1.32, 1.44]], events: [[0.34, 'whoosh'], [0.42, 'contact'], [0.78, 'tapHit'], [1.02, 'hop'], [1.33, 'whoosh'], [1.42, 'bigHit']] });
const laugh = clip(2.2, [
  { t: 0, stop: 1, squash: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0 },
  { t: 0.3, stop: 1, bodyR: [-14, 0, 0], headR: [-18, 0, 0], handR: [-0.52, 1.08, 0.1], grip: [-0.15, 1, 0], handL: [0.28, 0.46, 0.46] },
  ...[0, 1, 2, 3, 4, 5, 6, 7].map(i => ({ t: 0.42 + i * 0.13, stop: 1, squash: [i % 2 ? 1.05 : 0.94], headR: [i % 2 ? -22 : -13, 0, i % 4 < 2 ? 4 : -4] })),
  { t: 1.55, stop: 1, squash: [1], bodyR: [-10, 0, 0], handR: [-0.52, 1.08, 0.1], handL: [0.28, 0.46, 0.46], grip: [-0.15, 1, 0] },
  { t: 2.1, stop: 1, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0 },
], { next: 'idle', events: [[0.05, 'hop']] });

// Checkmate: a start of fright, the mace goes flying, he slumps, and up comes a little white flag.
const beaten = { squash: [0.88], bodyR: [12, 0, 0], headR: [16, 0, 0], handR: [-0.46, 0.92, 0.3], handL: [0.34, 0.3, 0.3] };
const surrender = clip(2.5, [
  { t: 0, stop: 1, root: 0, squash: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0, footL: 0, footR: 0, toeL: 0, toeR: 0 },
  { t: 0.12, stop: 1, root: [0, 0, 0], squash: [0.82] },
  { t: 0.28, root: [0, 0.26, 0], squash: [1.13], bodyR: [-12, 0, 0], headR: [-14, 0, 0], handR: [-0.6, 1.06, 0.14], handL: [0.6, 1.06, 0.14], grip: [-0.6, 0.8, 0], footL: [0.26, 0, 0.16], footR: [-0.26, 0, 0.16] },
  { t: 0.44, stop: 1, root: [0, 0, 0], squash: [0.86], footL: 0, footR: 0 }, { t: 0.56, squash: [1.03] },
  ...[0, 1, 2, 3].map(i => ({ t: 0.66 + i * 0.1, squash: [1], bodyR: [-6, 0, i % 2 ? 4 : -4], headR: [-4, i % 2 ? 9 : -9, 0], handR: [-0.52, 0.96, 0.24], handL: [0.52, 0.96, 0.24] })),
  { t: 1.35, stop: 1, squash: [0.84], bodyR: [17, 0, 0], headR: [22, 0, 0], handR: [-0.44, 0.34, 0.3], handL: [0.4, 0.32, 0.3], grip: [-0.1, 1, 0.3] },
  { t: 1.75, stop: 1, squash: [0.86], bodyR: [17, 0, 0], headR: [22, 0, 0], handR: [-0.42, 0.36, 0.32], handL: [0.36, 0.3, 0.3], grip: [-0.1, 1, 0.3] },
  { t: 2.1, stop: 1, ...beaten, grip: [0, 1, 0.1] }, { t: 2.5, stop: 1, ...beaten, grip: [0, 1, 0.1] },
], { next: 'surrendered', events: [[0.12, 'hop'], [0.44, 'land'], [1.0, 'drop'], [1.86, 'flag']] });
const surrendered = p => { const w = S(p * TAU * 2); return { ...beaten, headR: [16 + S(p * TAU) * 3, S(p * TAU) * 7, 0], handR: [-0.46 + w * 0.06, 0.92, 0.3], grip: [w * 0.55, 1, 0.1], squash: [0.88 + S(p * TAU) * 0.008] }; };

export class King extends Toon {
  static info = { label: 'King', height: 1.75, radius: 0.46, range: 0.98 };
  attacks = { bonk: { label: 'Mace', death: 'nail', freeze: 0.07, shake: 0.07, sfx: 'bonk' } };
  constructor(T) {
    super(T, BASE, {
      idle: { dur: 5, loop: true, fn: idle }, bonk, victory: laugh, surrender, surrendered: { dur: 2, loop: true, fn: surrendered },
      walk: { dur: 0.8, loop: true, speed: 0.64 / 0.8, events: [[0.03, 'step'], [0.43, 'step']],
        fn: waddle({ stride: 0.16, lift: 0.1, roll: 8, width: 0.19, sway: 0.06, bob: 0.04, twist: 8, arms: (w, c) => ({ handR: [-0.56, 0.5, 0.14 + c * 0.1], handL: [0.56, 0.46, 0.12 - c * 0.18] }) }) },
      ...reactions({ mid: 0.8, height: 1.75, depth: 0.44, light: 0.75, shiver: 'bodyR',
        flail: { bodyR: [-12, 0, 0], headR: [-18, 0, 10], handR: [-0.62, 1.1, 0.12], handL: [0.62, 1.1, 0.12], grip: [-0.6, 0.7, 0], footL: [0.28, -0.02, 0.22], footR: [-0.28, 0.02, 0.26], toeL: [-34, 20, 0], toeR: [-24, -20, 0] },
        sprawl: { bodyR: [0, 0, 0], headR: [-4, 0, 12], handR: [-0.74, 0.7, 0], handL: [0.74, 0.7, 0], grip: [-1, 0.3, 0], footL: [0.26, 0.02, 0.1], footR: [-0.26, 0.02, 0.1], toeL: [-10, 34, 0], toeR: [-10, -34, 0] },
        scared: { bodyR: [-14, 4, 0], headR: [8, -4, 0], handR: [-0.3, 0.86, 0.46], handL: [0.3, 0.88, 0.46], grip: [-0.6, 0.8, -0.2], footL: [0.13, 0, 0.12], footR: [-0.13, 0, 0.12], toeL: [0, -10, 0], toeR: [0, 10, 0] },
        ready: { bodyR: [6, -14, 0], headR: [-4, 14, 0], handR: [-0.46, 0.76, 0.3], grip: [0, 0.9, 0.4], handL: [0.42, 0.62, 0.42] } }),
    }, { mid: 0.8, bodyY: 0.1, neck: 0.88, hem: 0.3 });
    const m = this.m, body = this.bodyJ, head = this.head, main = m(T.main), deep = m(T.deep), fur = m(T.cloth), gold = m(T.gold, { double: true }), skin = m(T.skin), beard = m(T.beard), leather = m(T.leather);
    this.setFace(humanFace({ skin: T.skin, brow: T.beard, cheeks: 'rgba(235,90,80,.5)', heavy: 3.2, y: 12.5 }));
    this.faceMat = m(0xffffff, { map: this.faces.open });
    part(body, loft([[-0.02, 0, 0], [0.0, 0.36, 0.34], [0.2, 0.46, 0.45, 0, 0.01], [0.42, 0.455, 0.44, 0, 0.02], [0.74, 0.2, 0.19]], 10), main);
    part(body, loft([[-0.02, 0.36, 0.34], [0.05, 0.44, 0.42], [0.14, 0.465, 0.45]], 10), fur);
    part(body, loft([[0.27, 0.48, 0.47, 0, 0.018], [0.36, 0.48, 0.47, 0, 0.018]], 10), gold);
    part(body, ball(0.1, 0.09, 0.05, 5, 2), gold, 0, 0.315, 0.485);
    part(body, loft([[0.53, 0.36, 0.33], [0.62, 0.43, 0.38], [0.78, 0.18, 0.17]], 9), fur); // ermine collar
    part(body, loft([[-0.02, 0.46, 0.06, 0, -0.53], [0.38, 0.41, 0.07, 0, -0.5], [0.7, 0.26, 0.08, 0, -0.29]], 7), deep); // cape
    part(head, loft([[-0.02, 0, 0], [0.06, 0.23, 0.22], [0.24, 0.31, 0.3], [0.46, 0.255, 0.245]], 10, { face: { y: 0.265, h: 0.2, a: 1.0 } }), this.faceMat);
    part(head, ball(0.085, 0.075, 0.09, 6, 3), skin, 0, 0.225, 0.32);
    part(head, loft([[-0.22, 0, 0, 0, 0.2], [-0.05, 0.21, 0.12, 0, 0.18], [0.12, 0.31, 0.16, 0, 0.11], [0.25, 0.3, 0.06, 0, 0.03]], 8), beard);
    for (const s of [-1, 1]) part(head, ball(0.13, 0.055, 0.055, 5, 3), beard, s * 0.09, 0.145, 0.31, 0, s * 0.35, -s * 0.3); // moustache
    part(head, loft([[0.44, 0.23, 0.23], [0.62, 0.27, 0.27], [0.74, 0, 0]], 8), deep);
    part(head, crown(0.28, 0.3, 6, 1.18), gold, 0, 0.41, 0);
    part(head, loft([[0.39, 0.29, 0.29], [0.43, 0.325, 0.325], [0.48, 0.29, 0.29]], 9), gold);
    part(head, ball(0.065, 0.065, 0.065, 5, 2), gold, 0, 0.78, 0);
    this.arms({ x: 0.3, y: 0.76, a: 0.27, r: [0.11, 0.1, 0.105], sleeve: main, hand: fur, fist: ball(0.145, 0.13, 0.15, 6, 4) });
    for (const a of [this.armR, this.armL]) part(a.lower, loft([[-0.25, 0.11, 0.11], [-0.18, 0.15, 0.15], [-0.13, 0.1, 0.1]], 6), gold);
    this.feet(leather, 1.2);
    const mace = this.weapon = joint(this.armR.end); this.tipA = joint(mace, 0, 0.42, 0); this.tipB = joint(mace, 0, 0.78, 0);
    part(mace, loft([[-0.24, 0.035, 0.035], [0.5, 0.035, 0.035]], 4), leather);
    part(mace, ball(0.175, 0.175, 0.175, 8, 4, { face: { y: 0, h: 0.175, a: 1.57 } }), m(0xffffff, { map: shine(T) }), 0, 0.6, 0);
    part(mace, loft([[0.565, 0.186, 0.186], [0.635, 0.186, 0.186]], 8), main);
    const flag = this.whiteFlag = joint(this.armR.end); flag.visible = false;
    part(flag, loft([[-0.2, 0.024, 0.024], [0.72, 0.024, 0.024]], 4), leather);
    part(flag, new THREE.BoxGeometry(0.46, 0.32, 0.02), fur, -0.25, 0.54, 0);
    this.play('idle', 0);
  }
}
