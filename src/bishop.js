// The bishop: a mitre with a face, gliding on its robe. Carries a crook with a charged orb.
import * as THREE from 'three';
import { loft, ball, part, joint, paint, line } from './gfx.js';
import { clip } from './anim.js';
import { reactions } from './reactions.js';
import { Toon, humanFace, S, C, TAU } from './toon.js';

// badges are painted, not modelled: a cross on the mitre, a gold-edged stole on the robe
const mitre = T => paint(g => {
  g.fillStyle = T.cloth; g.fillRect(0, 0, 32, 32);
  line(g, 5, T.main, [16, 5], [16, 27]); line(g, 5, T.main, [8.5, 13], [23.5, 13]);
});
const stole = T => paint(g => {
  g.fillStyle = T.deep; g.fillRect(0, 0, 32, 32);
  for (const s of [-1, 1]) { g.fillStyle = T.gold; g.fillRect(16 + s * 6 - 4, 0, 8, 27); g.fillStyle = T.cloth; g.fillRect(16 + s * 6 - 2.8, 0, 5.6, 25.5); line(g, 1.6, T.main, [16 + s * 6, 17], [16 + s * 6, 22]); line(g, 1.6, T.main, [16 + s * 6 - 1.6, 18.6], [16 + s * 6 + 1.6, 18.6]); }
});
const BASE = { root: [0, 0.05, 0], handR: [-0.44, 0.62, 0.18], grip: [-0.05, 1, 0.05], handL: [0.36, 0.52, 0.26] };
const idle = p => { // hovers, nods off, catches itself
  const w = S(p * TAU), b = C(p * TAU * 2), q = Math.max(0, 1 - Math.abs(p - 0.72) / 0.13), nod = q * q * (3 - 2 * q);
  return { root: [0, 0.05 + b * 0.025, 0], bodyR: [nod * 4, w * 3, w * 1.5], headR: [nod * 20, w * 6, 0],
    handR: [-0.44, 0.62 + b * 0.012, 0.18], handL: [0.36, 0.52 + b * 0.015, 0.26] };
};
const glide = p => {
  const w = S(p * TAU), c = C(p * TAU);
  return { root: [w * 0.03, 0.09 + c * 0.03, 0], bodyR: [11, w * 4, -w * 4], headR: [-8, -w * 4, w * 3],
    handR: [-0.4, 0.64 + c * 0.02, 0.12], grip: [-0.08, 1, 0.24 + w * 0.05], handL: [0.34, 0.5, 0.06] };
};
const cast = clip(3.0, [
  { t: 0, stop: 1, root: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0, squash: 0 },
  { t: 0.24, root: [0, 0, -0.03], squash: [0.92], bodyR: [8, -18, 0], headR: [0, 14, 0], handR: [-0.42, 0.55, -0.05], grip: [-0.2, 1, -0.3], handL: [0.3, 0.6, 0.36] },
  { t: 0.55, root: [0, 0.24, -0.06], squash: [1.06], bodyR: [-10, -26, 0], headR: [-2, 24, 0], handR: [-0.38, 1.0, -0.04], grip: [-0.1, 1, -0.35], handL: [0.34, 0.86, 0.34] },
  { t: 0.8, stop: 1, root: [0, 0.28, -0.08], bodyR: [-13, -30, 0], headR: [0, 28, 0], handR: [-0.38, 1.04, -0.08], grip: [-0.05, 1, -0.45], handL: [0.32, 0.88, 0.36] },
  { t: 0.92, stop: 1, root: [0, 0.08, 0.1], squash: [0.96], bodyR: [15, 22, 0], headR: [-8, -20, 0], handR: [-0.16, 0.82, 0.44], grip: [-0.4, 0.45, 0.9], handL: [0.42, 0.6, -0.02] },
  // holds the spell while the target whirls
  { t: 1.3, root: [0, 0.16, 0.06], squash: [1], bodyR: [-4, 6, 0], headR: [-10, -4, 0], handR: [-0.3, 0.98, 0.3], grip: [-0.12, 1, 0.35], handL: [0.32, 0.98, 0.34] },
  { t: 1.7, root: [0, 0.22, 0.05], handR: [-0.28, 1.04, 0.3], handL: [0.3, 1.04, 0.32], bodyR: [-7, 4, 0] },
  { t: 2.45, stop: 1, root: [0, 0.24, 0.05], handR: [-0.3, 1.06, 0.28], handL: [0.32, 1.06, 0.3], bodyR: [-8, 0, 0], headR: [-14, 0, 0], grip: [-0.12, 1, 0.3] },
  { t: 2.95, stop: 1, root: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0 },
], { next: 'idle', events: [[0.26, 'charge'], [0.92, 'cast']] });
const bless = clip(2.0, [
  { t: 0, stop: 1, root: 0, tumble: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0 },
  { t: 0.5, root: [0, 0.34, 0], tumble: [0, 200, 0], bodyR: [-6, 0, 0], headR: [-10, 0, 0], handR: [-0.42, 0.98, 0.1], handL: [0.44, 0.98, 0.1] },
  { t: 0.95, stop: 1, root: [0, 0.3, 0], tumble: [0, 360, 0], handR: [-0.42, 1.02, 0.1], handL: [0.44, 1.02, 0.1] },
  { t: 1.35, stop: 1, root: [0, 0.05, 0], bodyR: [20, 0, 0], headR: [22, 0, 0], handR: [-0.42, 0.62, 0.16], grip: [0, 1, -0.5], handL: [0.1, 0.56, 0.34] },
  { t: 1.95, stop: 1, tumble: [0, 360, 0], bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0 },
], { next: 'idle', events: [[0.05, 'spin']] });

export class Bishop extends Toon {
  static info = { label: 'Bishop', height: 1.7, radius: 0.4, range: 1.5 };
  attacks = { cast: { label: 'Orb magic', death: 'zap', freeze: 0.08, shake: 0.1, sfx: 'zap' } };
  constructor(T) {
    super(T, BASE, {
      idle: { dur: 5.2, loop: true, fn: idle }, cast, victory: bless, walk: { dur: 1.1, loop: true, fn: glide, speed: 1.35 },
      ...reactions({ mid: 0.75, height: 1.7, depth: 0.36, light: 1, shiver: 'bodyR',
        flail: { bodyR: [-14, 0, 0], headR: [-18, 0, 10], handR: [-0.46, 0.98, 0.1], handL: [0.48, 0.98, 0.1], grip: [-0.5, 0.8, 0] },
        sprawl: { bodyR: [0, 0, 0], headR: [-4, 0, 10], handR: [-0.56, 0.72, 0], handL: [0.56, 0.72, 0], grip: [-0.6, 0.8, 0] },
        scared: { bodyR: [-16, 4, 0], headR: [6, -4, 0], handR: [-0.2, 0.74, 0.38], handL: [0.2, 0.78, 0.38], grip: [-0.5, 1, 0] },
        ready: { bodyR: [6, -14, 0], headR: [-4, 12, 0], handR: [-0.34, 0.68, 0.26], grip: [0, 0.8, 0.5], handL: [0.28, 0.72, 0.36] } }),
    }, { mid: 0.75, bodyY: 0.04, neck: 0.8, hem: 0.24 });
    const m = this.m, body = this.bodyJ, head = this.head, robe = m(T.deep), main = m(T.main), gold = m(T.gold), beard = m(T.beard), skin = m(T.skin);
    this.setFace(humanFace({ skin: T.skin, brow: T.beard, heavy: 3, y: 15 }));
    this.faceMat = m(0xffffff, { map: this.faces.open });
    part(body, loft([[-0.01, 0, 0], [-0.01, 0.42, 0.4], [0.3, 0.3, 0.29], [0.6, 0.21, 0.2]], 9, { face: { y: 0.24, h: 0.26, a: 0.95 } }), m(0xffffff, { map: stole(T) }));
    part(body, loft([[-0.02, 0.47, 0.45], [0.09, 0.4, 0.38]], 9), gold);
    part(body, loft([[0.43, 0.37, 0.335], [0.6, 0.28, 0.255], [0.76, 0.14, 0.14]], 9), main);
    part(body, loft([[0.415, 0.36, 0.325], [0.455, 0.385, 0.35]], 9), gold);
    part(head, loft([[-0.02, 0, 0], [0.04, 0.2, 0.19], [0.22, 0.285, 0.275], [0.4, 0.265, 0.255]], 10, { face: { y: 0.23, h: 0.17, a: 1.0 } }), this.faceMat);
    part(head, ball(0.06, 0.065, 0.08, 5, 3), skin, 0, 0.18, 0.285);
    part(head, loft([[-0.22, 0, 0, 0, 0.18], [-0.04, 0.15, 0.075, 0, 0.19], [0.1, 0.19, 0.09, 0, 0.19], [0.14, 0.1, 0.05, 0, 0.23]], 6), beard);
    part(head, loft([[0.36, 0.295, 0.285], [0.54, 0.35, 0.265], [0.7, 0.25, 0.16], [0.86, 0, 0]], 8, { face: { y: 0.6, h: 0.17, a: 0.75 } }), m(0xffffff, { map: mitre(T) }));
    part(head, loft([[0.35, 0.305, 0.295], [0.43, 0.335, 0.315]], 9), gold);
    this.arms({ x: 0.22, y: 0.66, a: 0.25, r: [0.085, 0.09, 0.095], sleeve: robe, hand: skin, fist: ball(0.125, 0.115, 0.13, 6, 3) });
    const st = this.weapon = joint(this.armR.end);
    part(st, loft([[-0.55, 0.028, 0.028], [0.62, 0.028, 0.028]], 4), m(T.leather));
    part(st, new THREE.TorusGeometry(0.14, 0.036, 3, 6, 4.6), gold, 0, 0.75, 0, 0, Math.PI / 2, -1.4);
    this.orb = part(st, ball(0.085, 0.085, 0.085, 5, 3), m(T.magic, { unlit: true }), 0, 0.76, 0);
    this.play('idle', 0);
  }
  secondary() {
    this.blinkFace();
    const hot = this.name === 'cast' && this.t > 0.25 && this.t < 2.4;
    this.orb.scale.setScalar((hot ? 1.5 : 1) + S(this.time * (hot ? 40 : 4)) * (hot ? 0.35 : 0.08));
  }
}
