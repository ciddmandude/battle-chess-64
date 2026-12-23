// Shared rig for the robed and round pieces: body, head, two reaching arms, two loose feet.
// Hand and foot targets are given from the floor, facing +z, right hand at -x.
import * as THREE from 'three';
import { mat, loft, ball, part, joint, paint, oval, line } from './gfx.js';
import { Actor, setRot, reach, aimY, eulerQ, vec } from './anim.js';

export const S = Math.sin, C = Math.cos, TAU = Math.PI * 2;
export const MOODS = ['open', 'half', 'closed', 'angry', 'scared', 'dead'];
export const TOON = {
  body: [0, 0, 0], bodyR: [0, 0, 0], headR: [0, 0, 0], grip: [0.05, 1, 0.12], fistR: [1], fistL: [1],
  footL: [0.16, 0, 0.05], footR: [-0.16, 0, 0.05], toeL: [0, 14, 0], toeR: [0, -14, 0],
};
export const D = Math.PI / 180;
// how far a pitched foot must rise for its toe or heel to stay on the floor
export const footLift = (deg, toe, heel) => Math.max(S(deg * D) * toe, -S(deg * D) * heel);
export const materials = (T, flash) => (color, o) => mat({ color, flash, ...o });

export class Toon extends Actor {
  constructor(T, base, clips, { mid, bodyY, neck, hem = 0 }) {
    super({ ...TOON, ...base }, clips, mid);
    this.team = T; this.bodyY = bodyY; this.hem = hem; this.footK = 1;
    this.bodyJ = joint(this.inner, 0, bodyY, 0); this.head = joint(this.bodyJ, 0, neck - bodyY, 0);
    this.m = materials(T, this.flash);
  }
  setFace(draw) { this.faces = Object.fromEntries(MOODS.map(k => [k, draw(k)])); }
  arms({ x, y, a, b = a, r, sleeve, top = sleeve, hand, fist }) {
    // six-sided tubes, ends pushed past the pivots; only the end that shows is capped
    const tube = (len, r0, r1, cap) => loft([...(cap ? [[-len - r1 * 0.6, 0, 0]] : []), [-len, r1, r1], [r0 * 0.4, r0, r0]], 6);
    const arm = s => {
      const upper = joint(this.bodyJ, s * x, y - this.bodyY, 0), lower = joint(upper, 0, -a, 0), end = joint(lower, 0, -b, 0);
      part(upper, tube(a, r[0], r[1], true), top); part(lower, tube(b, r[1], r[2]), sleeve); part(end, fist, hand);
      return { upper, lower, end, a, b };
    };
    this.armR = arm(-1); this.armL = arm(1);
  }
  feet(material, k = 1) {
    this.footK = k;
    const g = loft([[-0.14, 0, 0, 0, 0.06], [-0.08, 0.11, 0.085, 0, 0.083], [0.13, 0.135, 0.075, 0, 0.074], [0.27, 0, 0, 0, 0.03]].map(r => r.map(v => v * k)), 6, { axis: 'z' });
    this.footL = joint(this.inner); this.footR = joint(this.inner); part(this.footL, g, material); part(this.footR, g, material);
  }
  apply(p) {
    this.applyShared(p);
    // leaning tips the body up onto the edge of its base rather than through the floor
    this.bodyJ.position.set(p.body[0], this.bodyY + p.body[1] + Math.abs(S(p.bodyR[0] * D)) * this.hem, p.body[2]);
    setRot(this.bodyJ, p.bodyR); setRot(this.head, p.headR);
    const off = new THREE.Vector3(0, this.bodyY, 0);
    reach(this.armR, vec(p.handR).sub(off), new THREE.Vector3(-0.8, -0.6, -0.4), f => aimY(vec(p.grip), f.add(new THREE.Vector3(0, -0.2, 0.15))));
    reach(this.armL, vec(p.handL).sub(off), new THREE.Vector3(0.8, -0.6, -0.4), eulerQ([0, 0, 0]));
    this.armR.end.scale.setScalar(p.fistR[0]); this.armL.end.scale.setScalar(p.fistL[0]);
    if (this.footL) for (const [f, v, r] of [[this.footL, p.footL, p.toeL], [this.footR, p.footR, p.toeR]]) { f.position.copy(vec(v)); f.position.y += footLift(r[0], 0.25 * this.footK, 0.12 * this.footK); setRot(f, r); }
  }
}

// Rolling two-footed walk. Covers 4 * stride per cycle.
export const waddle = ({ stride = 0.13, lift = 0.09, roll = 8, width = 0.16, sway = 0.05, bob = 0.03, twist = 9, arms = (w, c) => ({}) }) => (p, t, who) => {
  const k = who?.stride ?? 1;
  const w = S(p * TAU), c = C(p * TAU), f = q => { q -= Math.floor(q); const u = (q - 0.5) * 2, e = u * u * (3 - 2 * u); return q < 0.5 ? [(stride - q * 4 * stride) * k, 0] : [(-stride + 2 * stride * e) * k, lift * S(u * Math.PI)]; };
  const l = f(p), r = f(p + 0.5);
  return { body: [w * sway, Math.abs(c) * bob, 0], bodyR: [4, -c * twist, -w * roll], headR: [0, c * twist * 0.7, w * roll * 0.6],
    footL: [width, l[1], l[0] + 0.03], footR: [-width, r[1], r[0] + 0.03], toeL: [-l[1] * 200, 8, 0], toeR: [-r[1] * 200, -8, 0], ...arms(w, c) };
};

// Painted face on a 32x32 decal whose border is the skin colour.
export const humanFace = ({ skin, brow, gap = 5.4, y = 14, lash = false, mouth = null, cheeks = null, heavy = 2.2 }) => mood => paint(g => {
  g.fillStyle = skin; g.fillRect(0, 0, 32, 32);
  if (cheeks) for (const s of [-1, 1]) oval(g, 16 + s * 9.5, y + 8, 3.2, 2.2, cheeks);
  for (const s of [-1, 1]) {
    g.save(); g.translate(16 + s * gap, y); g.scale(s, 1);
    if (mood === 'dead') { line(g, 2, '#2a1020', [-3, -3.5], [3, 3.5]); line(g, 2, '#2a1020', [3, -3.5], [-3, 3.5]); }
    else if (mood === 'closed') { line(g, 1.8, '#2a1020', [-3.4, 1], [0, 3], [3.6, 1]); line(g, heavy, brow, [-3, -7.5], [1, -9], [4.2, -7.5]); }
    else {
      const sc = mood === 'scared';
      oval(g, 0, 0, sc ? 4.7 : 4, sc ? 8 : 6.6, '#ffffff'); oval(g, -0.7, 0.8, sc ? 1.4 : 2.6, sc ? 2.2 : 5, '#180a1c');
      if (!sc) oval(g, 0.1, -1.5, 0.9, 1.5, '#ffffff');
      if (lash) line(g, 1.6, '#180a1c', [-3.6, -4.8], [0.4, -6.9], [3.4, -5], [6, -6.6]);
      if (mood === 'angry') {
        g.fillStyle = skin; g.beginPath(); g.moveTo(-6, -9); g.lineTo(6.5, -9); g.lineTo(6.5, -6); g.lineTo(-6, -1); g.fill();
        line(g, heavy, brow, [-4.4, -2], [4.6, -6.6]);
      } else if (mood === 'half') {
        g.fillStyle = skin; g.fillRect(-5.5, -8, 11, 8); line(g, 1.6, '#180a1c', [-4, 0], [0, 0.6], [4.2, 0]); line(g, heavy, brow, [-3, -7.8], [1, -9.2], [4.3, -7.6]);
      } else line(g, heavy, brow, ...(sc ? [[-3, -11.6], [4, -9.4]] : [[-3, -8.4], [1, -9.8], [4.4, -8.2]]));
    }
    g.restore();
  }
  if (mouth) mood === 'scared' || mood === 'dead' ? oval(g, 16, y + 12, 2.2, 2.6, '#5a1420') : mood === 'angry' ? line(g, 1.7, mouth, [13, y + 12.4], [16, y + 11.4], [19, y + 12.4]) : line(g, 1.9, mouth, [12.6, y + 11], [16, y + 12.6], [19.4, y + 11]);
});
