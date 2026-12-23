// Motion checks, debug only: game.motion(). Finds what makes animation feel wrong without watching it.
import * as THREE from 'three';
import { reachLog } from './anim.js';
const V = () => new THREE.Vector3(), r2 = x => +x.toFixed(2);

// the part of each piece that does the hitting, as local points on a joint
export const STRIKE = {
  slash: p => [p.weapon, [0.4, 0.6, 0.8, 1.0].map(y => [0, y, 0])], punch: p => [p.shield, [[0, 0, 0.06], [0, 0.15, 0.06], [0, -0.15, 0.06]]],
  jab: p => [p.weapon, [[0, 0.88, 0], [0, 0.75, 0]]], smash: p => [p.armR.end, [[0, 0, 0.2], [0, -0.15, 0.05], [0, 0, 0]]],
  uppercut: p => [p.armR.end, [[0, 0, 0.1], [0, 0.1, 0], [0, 0, 0]]], bonk: p => [p.weapon, [[0, 0.6, 0], [0, 0.6, 0.17], [0, 0.6, -0.17], [0, 0.77, 0]]],
};
const tri = new THREE.Triangle();
function gap(points, victim) { // distance from the striking part to the nearest surface
  let best = 9; const q = V(), w = [V(), V(), V()];
  victim.root.traverse(o => {
    if (!o.isMesh) return; for (let a = o; a; a = a.parent) if (a === victim.weapon) return;
    const P = o.geometry.attributes.position, I = o.geometry.index, n = (I ?? P).count;
    for (let i = 0; i < n; i += 3) {
      for (let k = 0; k < 3; k++) w[k].fromBufferAttribute(P, I ? I.getX(i + k) : i + k).applyMatrix4(o.matrixWorld);
      tri.set(...w); for (const p of points) { tri.closestPointToPoint(p, q); best = Math.min(best, q.distanceTo(p)); }
    }
  });
  return best;
}
export const strikePoints = (p, name) => { const [j, pts] = STRIKE[name](p); return pts.map(a => j.localToWorld(new THREE.Vector3(...a))); };
export const contactGap = (a, name, v) => { a.root.updateMatrixWorld(true); v.root.updateMatrixWorld(true); return r2(gap(strikePoints(a, name), v)); };

function lowest(p) {
  let y = 9, who = ''; const v = V();
  p.root.traverse(o => { if (!o.isMesh) return; const P = o.geometry.attributes.position; for (let i = 0; i < P.count; i++) { v.fromBufferAttribute(P, i).applyMatrix4(o.matrixWorld); if (v.y < y) { y = v.y; let a = o; while (a && !['weapon', 'armR', 'armL', 'head', 'legL', 'legR', 'footL', 'footR'].some(k => (p[k]?.end ?? p[k]) === a && (who = k))) a = a.parent; if (!a) who = 'body'; } } });
  return [y, who];
}
export function motion(p, names) {
  const out = [];
  for (const name of names) {
    const c = p.clips[name], dt = 1 / 60, ankles = [p.legL?.end ?? p.footL, p.legR?.end ?? p.footR]; if (!c) continue;
    p.root.position.set(0, 0, 0); p.root.rotation.y = 0; p.play('idle', 0); p.update(dt); p.play(name, 0);
    let slide = 0, low = [9, ''], lowT = 0, over = 0, overT = 0, jerk = 0, jerkT = 0, prev = null, pv = null, peak = 0, peakT = 0; reachLog.on = true;
    const end = c.loop ? c.dur * 2 : c.dur + 0.3;
    for (let t = 0; t < end; t += dt) {
      reachLog.max = 0; p.update(dt); if (name === 'walk') p.root.position.z += c.speed * dt; p.root.updateMatrixWorld(true);
      if (reachLog.max > over) { over = reachLog.max; overT = t; }
      const [y, who] = lowest(p); if (y < low[0]) { low = [y, who]; lowT = t; }
      const now = [...ankles.filter(Boolean), p.armR.end, p.armL.end, p.head].map(j => j.getWorldPosition(V()));
      if (prev) {
        const nf = ankles.filter(Boolean).length, vel = now.map((q, i) => q.clone().sub(prev[i]).divideScalar(dt));
        for (let i = 0; i < nf; i++) { const rest = p.legL ? 0.14 : 0.004; if (now[i].y < rest && prev[i].y < rest) slide = Math.max(slide, Math.hypot(vel[i].x, vel[i].z)); }
        if (pv) for (let i = nf; i < vel.length; i++) { const j = vel[i].distanceTo(pv[i]); if (j > jerk) { jerk = j; jerkT = t; } }
        const s = vel[nf].length(); if (s > peak) { peak = s; peakT = t; } pv = vel;
      }
      prev = now;
    }
    reachLog.on = false;
    out.push(`${p.kind} ${name}: slide ${r2(slide)} | low ${r2(low[0])} ${low[1]} @${r2(lowT)} | overreach ${r2(over)} @${r2(overT)} | jerk ${r2(jerk)} @${r2(jerkT)} | hand peak ${r2(peak)} @${r2(peakT)}`);
  }
  return out;
}
