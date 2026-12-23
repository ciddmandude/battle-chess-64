// The pawn: a ball on a collar on a bell, with feet. A chess pawn that grew arms and an attitude.
import { loft, ball, part, joint, paint, oval, line, sheen } from './gfx.js';
import { clip } from './anim.js';
import { reactions } from './reactions.js';
import { Toon, S, C, TAU, waddle } from './toon.js';

const face = T => mood => paint(g => {
  g.fillStyle = T.main; g.fillRect(0, 0, 32, 32); sheen(g, T.light, T.deep, 24, 6.5, 6.5);
  g.save(); g.translate(16, 17); g.scale(0.8, 0.84); g.translate(-16, -17);
  for (const s of [-1, 1]) {
    g.save(); g.translate(16 + s * 5.6, 17); g.scale(s, 1);
    if (mood === 'dead') { line(g, 2.4, '#ffffff', [-3, -3.5], [3, 3.5]); line(g, 2.4, '#ffffff', [3, -3.5], [-3, 3.5]); }
    else if (mood === 'closed') line(g, 2, T.dark, [-3.6, 0], [0, 2], [3.6, 0]);
    else {
      const scared = mood === 'scared';
      oval(g, 0, 0, scared ? 5.2 : 4.7, scared ? 9 : 7.6, '#ffffff');
      oval(g, -1, scared ? 1 : 0.8, scared ? 1.5 : 2.5, scared ? 2.4 : 5, '#180a1c');
      if (mood === 'half') { g.fillStyle = T.main; g.fillRect(-6, -9, 12, 9); line(g, 2, T.dark, [-4.4, 0], [4.4, -1]); line(g, 2.6, T.dark, [-4.6, -4], [4.8, -7.6]); }
      else if (!scared) {
        oval(g, -0.2, -1.6, 0.9, 1.5, '#ffffff');
        g.fillStyle = T.main; g.beginPath(); g.moveTo(-6, -10); g.lineTo(7, -10); g.lineTo(7, -7); g.lineTo(-6, -1.6); g.fill();
        line(g, 2.6, T.dark, [-4.6, -2.4], [4.8, -6.8]);
      } else line(g, 2, T.dark, [-3, -11.5], [4, -9.5]);
    }
    g.restore();
  }
  if (mood === 'scared') oval(g, 16, 28.5, 2.6, 2, T.dark);
  g.restore();
});

const BASE = { handR: [-0.36, 0.42, 0.2], grip: [0.05, 1, 0.12], handL: [0.36, 0.36, 0.14] };
const idle = p => {
  const w = S(p * TAU), b = C(p * TAU * 2);
  return { body: [w * 0.015, b * 0.01, 0], bodyR: [0, w * 5, w * 3], headR: [b * 2, w * 14, -w * 4],
    handR: [-0.36, 0.42 + b * 0.01, 0.2], handL: [0.36, 0.36 + b * 0.02, 0.14] };
};
const jab = clip(1.3, [
  { t: 0, stop: 1, root: 0, body: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0, footL: 0, toeL: 0, toeR: 0, squash: 0 },
  { t: 0.3, body: [0, -0.03, -0.09], bodyR: [-7, -36, 0], headR: [2, 34, 0], handR: [-0.34, 0.42, -0.08], grip: [0.6, 0.12, 0.8], handL: [0.2, 0.44, 0.28] },
  { t: 0.46, stop: 1, body: [0, -0.045, -0.12], bodyR: [-9, -42, 0], headR: [3, 40, 0], handR: [-0.32, 0.42, -0.13], grip: [0.68, 0.1, 0.74], squash: [0.93], footL: 0 },
  { t: 0.51, footL: [0.16, 0.09, 0.3], toeL: [-24, 8, 0] },
  { t: 0.56, stop: 1, body: [0, -0.03, 0.31], bodyR: [14, 28, 0], headR: [-8, -26, 0], handR: [-0.2, 0.46, 0.33], grip: [-0.47, 0.22, 0.86], handL: [0.38, 0.4, -0.08], squash: [1.04], footL: [0.17, 0, 0.5], toeL: [0, 8, 0], toeR: [22, -22, 0] },
  { t: 0.64, body: [0, -0.02, 0.27], bodyR: [10, 24, 0] }, { t: 0.88, stop: 1, body: [0, -0.02, 0.28], bodyR: [11, 25, 0], handR: [-0.2, 0.45, 0.31], footL: [0.17, 0, 0.5], toeR: [22, -22, 0] },
  { t: 1.04, footL: [0.16, 0.07, 0.26], body: [0, 0.02, 0.12] },
  { t: 1.24, stop: 1, root: 0, body: 0, bodyR: 0, headR: 0, handR: 0, grip: 0, handL: 0, footL: 0, toeL: 0, toeR: 0, squash: [1] },
], { next: 'idle', events: [[0.47, 'whoosh'], [0.55, 'contact'], [0.57, 'step']] });
const cheer = clip(1.7, [
  { t: 0, stop: 1, root: 0, squash: 0, handR: 0, handL: 0, headR: 0, footL: 0, footR: 0 },
  ...[0, 0.5].flatMap(o => [
    { t: 0.14 + o, stop: 1, root: [0, 0, 0], squash: [0.8], handR: [-0.38, 0.4, 0.16], handL: [0.38, 0.4, 0.16] },
    { t: 0.34 + o, root: [0, 0.38, 0], squash: [1.12], handR: [-0.38, 0.72, 0.1], handL: [0.4, 0.72, 0.06], headR: [-12, o ? -14 : 14, 0], footL: [0.22, -0.02, 0.05], footR: [-0.22, -0.02, 0.05] },
    { t: 0.52 + o, stop: 1, root: [0, 0, 0], squash: [0.84], footL: 0, footR: 0 }]),
  { t: 1.2, squash: [1] }, { t: 1.6, stop: 1, handR: 0, handL: 0, headR: 0 },
], { next: 'idle', events: [[0.14, 'hop'], [0.52, 'land'], [0.64, 'hop'], [1.02, 'land']] });

export class Pawn extends Toon {
  static info = { label: 'Pawn', height: 1.3, radius: 0.34, range: 1.1 };
  attacks = { jab: { label: 'Spear', death: 'knock', freeze: 0.1, shake: 0.12, sfx: 'hit' } };
  constructor(T) {
    super(T, BASE, {
      idle: { dur: 2.4, loop: true, fn: idle }, jab, victory: cheer,
      walk: { dur: 0.5, loop: true, fn: waddle({ arms: (w, c) => ({ handL: [0.38, 0.36, 0.1 - c * 0.12] }) }), speed: 0.52 / 0.5, events: [[0.02, 'step'], [0.27, 'step']] },
      ...reactions({ mid: 0.6, height: 1.3, depth: 0.3, light: 1, shiver: 'bodyR',
        flail: { bodyR: [-14, 0, 0], headR: [-16, 0, 8], handR: [-0.44, 0.66, 0.14], handL: [0.44, 0.68, 0.14], footL: [0.24, -0.05, 0.14], footR: [-0.24, -0.02, 0.2], toeL: [-30, 20, 0], toeR: [-20, -20, 0] },
        sprawl: { bodyR: [0, 0, 0], headR: [0, 0, 8], handR: [-0.5, 0.46, 0.02], handL: [0.5, 0.46, 0.02], footL: [0.22, 0.02, 0.06], footR: [-0.22, 0.02, 0.06], toeL: [-10, 30, 0], toeR: [-10, -30, 0] },
        scared: { body: [0, -0.03, -0.05], bodyR: [-17, 6, 0], headR: [8, -6, 0], handR: [-0.27, 0.6, 0.27], handL: [0.27, 0.62, 0.27], grip: [-0.6, 0.8, -0.1], footL: [0.12, 0, 0.1], footR: [-0.12, 0, 0.1], toeL: [-8, -8, 0], toeR: [-8, 8, 0] },
        ready: { body: [0, -0.02, 0.03], bodyR: [10, -16, 0], headR: [-6, 14, 0], handR: [-0.3, 0.36, 0.26], grip: [0.12, 0.28, 1], handL: [0.24, 0.36, 0.34] } }),
    }, { mid: 0.6, bodyY: 0.1, neck: 0.6, hem: 0.2 });
    const m = this.m, robe = m(T.deep), gold = m(T.gold), warm = m(T.warm), wood = m(T.leather), steel = m(0xe6ebf7), body = this.bodyJ, head = this.head;
    this.setFace(face(T)); this.faceMat = m(0xffffff, { map: this.faces.open });
    part(body, loft([[0.01, 0, 0], [0.01, 0.34, 0.32], [0.22, 0.24, 0.23], [0.47, 0.17, 0.165]], 8), robe);
    part(body, loft([[-0.01, 0.35, 0.33], [0.05, 0.385, 0.365], [0.11, 0.3, 0.28]], 8), gold);
    part(body, loft([[0.43, 0.15, 0.14], [0.485, 0.28, 0.27], [0.54, 0.18, 0.17]], 8), gold);
    part(head, loft([[0, 0, 0], [0.09, 0.24, 0.235], [0.3, 0.33, 0.325], [0.5, 0.25, 0.245], [0.61, 0, 0]], 10,
      { face: { y: 0.31, h: 0.285, a: 1.2 } }), this.faceMat);
    part(head, ball(0.085, 0.085, 0.085, 5, 2), gold, 0, 0.63, 0);
    this.arms({ x: 0.15, y: 0.5, a: 0.16, r: [0.062, 0.06, 0.06], sleeve: robe, hand: warm, fist: ball(0.125, 0.115, 0.13, 6, 3) });
    this.feet(warm);
    const sp = this.weapon = joint(this.armR.end);
    part(sp, loft([[-0.34, 0.028, 0.028], [0.62, 0.028, 0.028]], 4), wood);
    part(sp, loft([[0.58, 0, 0], [0.64, 0.035, 0.09], [0.88, 0, 0]], 4, { flat: true }), steel);
    this.play('idle', 0);
  }
}
