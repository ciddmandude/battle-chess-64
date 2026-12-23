// Measures a piece against the numeric rules in the two style guides. Debug only: game.audit()
import * as THREE from 'three';
const FAMILY = (h, s, v) => v < 0.16 ? 'black' : s < 0.16 ? (v > 0.75 ? 'white' : 'grey') : h < 15 || h >= 345 ? 'red' : h < 45 ? 'orange' : h < 70 ? 'yellow' : h < 165 ? 'green' : h < 195 ? 'cyan' : h < 260 ? 'blue' : 'purple';
function hsv(r, g, b) {
  const M = Math.max(r, g, b), d = M - Math.min(r, g, b); let h = 0;
  if (d) h = M === r ? ((g - b) / d) % 6 : M === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return [(h * 60 + 360) % 360, M ? d / M : 0, M];
}
export function audit(p) {
  p.play('idle', 0); p.apply(p.base); p.root.updateMatrixWorld(true);
  const inv = p.root.matrixWorld.clone().invert(), all = new THREE.Box3(), head = new THREE.Box3(), foot = new THREE.Box3(), body = new THREE.Box3();
  const mats = new Set(), maps = new Set(), joints = new Set(), pix = new Map(), fam = {}; let tris = 0, headTris = 0, area = 0, sat = 0, satA = 0, val = 0;
  const feet = p.legL ? p.legL.end : p.footL, v = [0, 1, 2].map(() => new THREE.Vector3()), c = new THREE.Color();
  const under = (o, j) => { for (; o; o = o.parent) if (o === j) return true; return false; };
  p.root.traverse(o => {
    if (!o.isMesh) return;
    const g = o.geometry, P = g.attributes.position, U = g.attributes.uv, I = g.index, n = (I ?? P).count, mt = o.material, map = mt.uniforms.uMap.value;
    const inHead = under(o, p.head), inWeapon = p.weapon && under(o, p.weapon), inFoot = feet && under(o, feet);
    mats.add(mt); joints.add(o.parent); tris += n / 3; if (inHead) headTris += n / 3;
    if (map) { maps.add(map); if (!pix.has(map)) pix.set(map, map.image.getContext('2d').getImageData(0, 0, map.image.width, map.image.height)); }
    for (let i = 0; i < n; i += 3) {
      let u = 0, w = 0;
      for (let k = 0; k < 3; k++) {
        const j = I ? I.getX(i + k) : i + k; v[k].fromBufferAttribute(P, j).applyMatrix4(o.matrixWorld).applyMatrix4(inv); u += U.getX(j) / 3; w += U.getY(j) / 3;
        if (!inWeapon) all.expandByPoint(v[k]); if (inHead) head.expandByPoint(v[k]); if (inFoot) foot.expandByPoint(v[k]);
        if (!inWeapon && !under(o, p.armR.upper) && !under(o, p.armL.upper)) body.expandByPoint(v[k]);
      }
      const a = v[1].clone().sub(v[0]).cross(v[2].clone().sub(v[0])).length() / 2;
      c.copy(mt.uniforms.uColor.value); let alpha = 1;
      if (map) {
        const im = pix.get(map), wrap = map.wrapS === THREE.RepeatWrapping, f = x => wrap ? x - Math.floor(x) : Math.min(0.999, Math.max(0, x));
        const q = (Math.floor((1 - f(w)) * 0.999 * im.height) * im.width + Math.floor(f(u) * im.width)) * 4; alpha = im.data[q + 3] / 255;
        c.r *= im.data[q] / 255; c.g *= im.data[q + 1] / 255; c.b *= im.data[q + 2] / 255;
      }
      if (alpha < 0.5) continue;
      const [h, s, V] = hsv(c.r, c.g, c.b), F = FAMILY(h, s, V);
      fam[F] = (fam[F] ?? 0) + a; area += a; val += V * a; if (s >= 0.16) { sat += s * a; satA += a; }
    }
  });
  const H = all.max.y, r = x => Math.round(x * 100);
  return { piece: p.kind, team: p.team.name, tris, headTris: r(headTris / tris) + '%', parts: joints.size, materials: mats.size, textures: maps.size,
    height: +H.toFixed(2), headShare: r((head.max.y - head.min.y) / H) + '%', footShare: feet ? r((foot.max.z - foot.min.z) / H) + '%' : '-', width: r((all.max.x - all.min.x) / H) + '%',
    sat: +(sat / satA).toFixed(2), value: +(val / area).toFixed(2), colours: Object.entries(fam).sort((a, b) => b[1] - a[1]).filter(e => e[1] / area > 0.04).map(([k, a]) => k + ' ' + r(a / area)).join(', ') };
}
