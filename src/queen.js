// The queen: a bell gown, tall crown, long gloves and the best uppercut on the board.
import { loft, ball, part, joint, crown } from './gfx.js';
import { clip } from './anim.js';
import { reactions } from './reactions.js';
import { Toon, humanFace, S, C, TAU, waddle } from './toon.js';

const BASE = { handR: [-0.44, 0.56, 0.12], handL: [0.44, 0.56, 0.12], footL: [0.12, 0, 0.12], footR: [-0.12, 0, 0.12] };
const idle = p => { // hand on hip, weight shifts, a flick of the head
  const w = S(p * TAU), b = C(p * TAU * 2), q = Math.max(0, 1 - Math.abs(p - 0.66) / 0.1), f = q * q * (3 - 2 * q);
  return { body: [w * 0.02, 0, 0], bodyR: [0, -8, w * 2.5], headR: [-4 - f * 8, 12 + f * 22, -w * 4 + f * 8],
    handR: [-0.25, 0.52, 0.14], handL: [0.42, 0.56 + b * 0.015 + f * 0.2, 0.14 + f * 0.06], squash: [1 + b * 0.006] };
};
const spinup = clip(2.4, [
  { t: 0, stop: 1, root: 0, tumble: 0, squash: 0, body: 0, bodyR: 0, headR: 0, handR: 0, handL: 0, fistR: [1], footL: 0, footR: 0 },
  { t: 0.24, stop: 1, tumble: [0, -50, 0], squash: [0.92], bodyR: [4, 0, 0], handR: [-0.16, 0.66, 0.28], handL: [0.3, 0.6, 0.28] },
  // pirouette in, arms out
  { t: 0.45, root: [0, 0.08, 0.06], tumble: [0, 240, 0], squash: [1.05], handR: [-0.56, 0.84, 0.02], handL: [0.56, 0.84, 0.02] },
  { t: 0.75, root: [0, 0.1, 0.22], tumble: [0, 840, 0], squash: [1.07], handR: [-0.58, 0.9, 0], handL: [0.58, 0.9, 0], bodyR: [0, 0, 0] },
  // plant and coil
  { t: 1.0, stop: 1, root: [0, 0, 0.32], tumble: [0, 1080, 0], squash: [0.8], bodyR: [14, -42, 0], headR: [-10, 38, 0], handR: [-0.3, 0.42, -0.1], handL: [0.22, 0.72, 0.36] },
  { t: 1.1, stop: 1, bodyR: [15, -46, 0], squash: [0.78], root: [0, 0, 0.32], handR: [-0.3, 0.4, -0.13], fistR: [1] },
  // uppercut
  { t: 1.19, root: [0, 0.04, 0.72], squash: [1.06], bodyR: [2, 24, 0], headR: [-10, -18, 0], handR: [-0.12, 0.76, 0.5], handL: [0.4, 0.5, -0.05], fistR: [2] },
  { t: 1.32, root: [0, 0.42, 0.78], squash: [1.14], bodyR: [-14, 40, 0], headR: [-18, -30, 0], handR: [-0.12, 1.42, 0.2], handL: [0.42, 0.44, -0.1], fistR: [1.4], footL: [0.12, -0.05, 0.05], footR: [-0.12, -0.02, 0.18] },
  { t: 1.44, fistR: [1] },
  { t: 1.62, stop: 1, root: [0, 0, 0.74], squash: [0.86], footL: 0, footR: 0, bodyR: [0, 24, 0] },
  { t: 1.76, stop: 1, squash: [1], handR: [-0.2, 1.3, 0.16], headR: [-14, -16, 0] }, { t: 1.95, stop: 1, bodyR: [-4, 20, 0], handR: [-0.2, 1.3, 0.16], root: [0, 0, 0.74] },
  { t: 2.12, root: [0, 0.16, 0.36], squash: [1.03] },
  { t: 2.32, stop: 1, root: 0, squash: [1], tumble: [0, 1080, 0], body: 0, bodyR: 0, headR: 0, handR: 0, handL: 0 },
], { next: 'idle', trail: [[1.12, 1.36]], events: [[0.25, 'spin'], [1.12, 'whoosh'], [1.2, 'contact'], [1.62, 'land']] });
const curtsy = clip(2.0, [
  { t: 0, stop: 1, root: 0, tumble: 0, body: 0, bodyR: 0, headR: 0, handR: 0, handL: 0, squash: 0 },
  { t: 0.45, tumble: [0, 250, 0], root: [0, 0.06, 0], handR: [-0.54, 0.8, 0], handL: [0.54, 0.8, 0] },
  { t: 0.75, stop: 1, tumble: [0, 360, 0], root: [0, 0, 0], handR: [-0.56, 0.56, 0.06], handL: [0.56, 0.56, 0.06] },
  { t: 1.05, stop: 1, squash: [0.86], bodyR: [16, 0, 0], headR: [16, 0, 6] }, { t: 1.3, stop: 1, squash: [0.86], bodyR: [16, 0, 0], headR: [16, 0, 6], handR: [-0.56, 0.56, 0.06], handL: [0.56, 0.56, 0.06] },
  { t: 1.6, stop: 1, squash: [1], bodyR: [-4, 0, 0], headR: [-12, 10, -5] },
  { t: 1.95, stop: 1, tumble: [0, 360, 0], bodyR: 0, headR: 0, handR: 0, handL: 0 },
], { next: 'idle', events: [[0.05, 'spin']] });

export class Queen extends Toon {
  static info = { label: 'Queen', height: 1.6, radius: 0.4, range: 0.72 };
  attacks = { uppercut: { label: 'Spin uppercut', death: 'launch', freeze: 0.16, shake: 0.22, sfx: 'hit' } };
  constructor(T) {
    super(T, BASE, {
      idle: { dur: 4.4, loop: true, fn: idle }, uppercut: spinup, victory: curtsy,
      walk: { dur: 0.66, loop: true, speed: 0.72 / 0.66, events: [[0.02, 'step'], [0.35, 'step']],
        fn: waddle({ stride: 0.18, lift: 0.07, roll: 3, width: 0.1, sway: 0.045, bob: 0.025, twist: 13, arms: (w, c) => ({ handR: [-0.4, 0.56, 0.08 + c * 0.16], handL: [0.4, 0.56, 0.08 - c * 0.16], headR: [-6, c * 9, 0] }) }) },
      ...reactions({ mid: 0.75, height: 1.6, depth: 0.32, light: 1.05, shiver: 'bodyR',
        flail: { bodyR: [-14, 0, 0], headR: [-20, 0, 10], handR: [-0.48, 1.02, 0.1], handL: [0.48, 1.02, 0.1], footL: [0.2, -0.02, 0.24], footR: [-0.2, 0.02, 0.28], toeL: [-34, 10, 0], toeR: [-24, -10, 0] },
        sprawl: { bodyR: [0, 0, 0], headR: [-4, 0, 12], handR: [-0.6, 0.76, 0], handL: [0.6, 0.76, 0], footL: [0.18, -0.02, 0.1], footR: [-0.18, -0.02, 0.1], toeL: [-10, 34, 0], toeR: [-10, -34, 0] },
        scared: { bodyR: [-16, 5, 0], headR: [6, -5, 0], handR: [-0.2, 0.92, 0.3], handL: [0.2, 0.92, 0.3], footL: [0.09, 0, 0.14], footR: [-0.09, 0, 0.14] },
        ready: { bodyR: [6, -22, 0], headR: [-4, 20, 0], handR: [-0.24, 0.74, 0.26], handL: [0.2, 0.84, 0.42] } }),
    }, { mid: 0.75, bodyY: 0.05, neck: 0.82, hem: 0.24 });
    const m = this.m, body = this.bodyJ, head = this.head, main = m(T.main), deep = m(T.deep), cloth = m(T.cloth), gold = m(T.gold, { double: true }), hair = m(T.hair), skin = m(T.skin);
    this.setFace(humanFace({ skin: T.skin, brow: T.hair, lash: true, mouth: '#c01838', cheeks: 'rgba(240,80,90,.45)', gap: 5, y: 13.5, heavy: 1.8 }));
    this.faceMat = m(0xffffff, { map: this.faces.open });
    part(body, loft([[-0.01, 0, 0], [-0.01, 0.45, 0.43], [0.22, 0.37, 0.35], [0.44, 0.15, 0.135]], 10), main);
    part(body, loft([[-0.02, 0.46, 0.44], [0.03, 0.5, 0.48], [0.09, 0.42, 0.4]], 10), cloth);
    part(body, loft([[0.4, 0.15, 0.135], [0.6, 0.215, 0.185], [0.78, 0.09, 0.09]], 8), deep);
    part(body, loft([[0.4, 0.17, 0.155], [0.46, 0.18, 0.165]], 8), gold);
    part(body, loft([[0.68, 0.16, 0.14], [0.76, 0.28, 0.25], [0.8, 0.14, 0.13]], 8), cloth); // ruff
    part(head, loft([[-0.03, 0, 0], [0.04, 0.18, 0.18], [0.21, 0.28, 0.275], [0.42, 0.24, 0.23]], 10, { face: { y: 0.235, h: 0.22, a: 1.0 } }), this.faceMat);
    part(head, ball(0.04, 0.04, 0.055, 5, 2), skin, 0, 0.18, 0.28);
    // hair: a shell behind, a fringe and two curls
    part(head, loft([[0.02, 0.17, 0.1, 0, -0.14], [0.22, 0.31, 0.22, 0, -0.09], [0.42, 0.29, 0.26, 0, -0.035], [0.56, 0, 0, 0, -0.03]], 9), hair);
    part(head, loft([[0.35, 0.3, 0.295, 0, 0.005], [0.47, 0.26, 0.255], [0.57, 0, 0]], 9), hair);
    this.curls = [-1, 1].map(s => { const j = joint(head, s * 0.28, 0.3, -0.02); part(j, loft([[-0.44, 0, 0], [-0.3, 0.085, 0.085], [-0.1, 0.09, 0.09], [0.06, 0, 0]], 5), hair); return j; });
    this.curlA = 0; this.curlV = 0;
    part(head, crown(0.18, 0.27, 6, 1.35), gold, 0, 0.45, -0.01);
    part(head, ball(0.055, 0.065, 0.04, 5, 2), main, 0, 0.52, 0.185);
    this.arms({ x: 0.18, y: 0.7, a: 0.23, b: 0.25, r: [0.05, 0.048, 0.055], sleeve: cloth, top: main, hand: cloth, fist: ball(0.105, 0.105, 0.115, 6, 4) });
    for (const a of [this.armR, this.armL]) part(a.upper, ball(0.125, 0.11, 0.12, 6, 3), main);
    this.feet(gold, 1.02);
    this.tipA = joint(this.armR.end, -0.1, 0, 0); this.tipB = joint(this.armR.end, 0.1, 0, 0.06);
    this.play('idle', 0);
  }
  secondary(dt) { // curls fling outward when the gown spins
    this.blinkFace(); if (dt <= 0) return;
    const y = this.tumble.rotation.y, spin = Math.abs(y - (this.lastY ?? y)) / dt; this.lastY = y;
    this.curlV += ((Math.min(1.15, spin * 0.05) - this.curlA) * 140 - this.curlV * 10) * dt; this.curlA += this.curlV * dt;
    this.curls.forEach((c, i) => c.rotation.set(0, 0, (i ? 1 : -1) * (0.08 + this.curlA)));
  }
}
