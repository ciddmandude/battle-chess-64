// Board on a stone plinth in a meadow. Scenery stays duller than the characters.
import * as THREE from 'three';
import { mat, paint, part, oval, line, loft } from './gfx.js';
export const TILE = 1.7;
export const at = (file, rank) => new THREE.Vector3((file - 3.5) * TILE, 0, (rank - 3.5) * TILE);

export function buildStage(scene) { // returns the trees, so the game can clear any the camera backs into
  const trees = [];
  const marble = paint(g => {
    g.fillStyle = '#ffffff'; g.fillRect(0, 0, 32, 32);
    line(g, 1, '#eeeef3', [2, 9], [11, 13], [17, 8], [30, 14]); line(g, 1, '#f1f1f5', [5, 27], [14, 21], [25, 25]);
    g.strokeStyle = '#c2c2cf'; g.lineWidth = 1.4; g.strokeRect(0.4, 0.4, 31.2, 31.2);
    line(g, 1.2, '#ffffff', [2, 30], [2, 2], [30, 2]);
  });
  const quads = { 0: [], 1: [] };
  for (let f = 0; f < 8; f++) for (let r = 0; r < 8; r++) quads[(f + r) % 2].push(at(f, r));
  [[1, 0x6f86a8], [0, 0xf0e2c0]].forEach(([k, color]) => {
    const g = new THREE.PlaneGeometry(TILE, TILE).rotateX(-Math.PI / 2);
    const pos = [], nor = [], uv = [], idx = [];
    quads[k].forEach((q, i) => {
      for (let v = 0; v < 4; v++) { pos.push(g.attributes.position.getX(v) + q.x, 0, g.attributes.position.getZ(v) + q.z); nor.push(0, 1, 0); uv.push(g.attributes.uv.getX(v), g.attributes.uv.getY(v)); }
      g.index.array.forEach(n => idx.push(n + i * 4));
    });
    const all = new THREE.BufferGeometry();
    all.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); all.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3)); all.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); all.setIndex(idx);
    part(scene, all, mat({ color, map: marble }));
  });
  const brick = paint(g => {
    g.fillStyle = '#8f8374'; g.fillRect(0, 0, 32, 32);
    [[0, 0], [16, 0], [-8, 16], [8, 16], [24, 16]].forEach(([x, y], i) => { g.fillStyle = ['#b9ac97', '#c4b7a0', '#b1a48f', '#bfb29b', '#b1a48f'][i]; g.fillRect(x + 1, y + 1, 14, 14); });
  }, 32, 32, true);
  const W = 8 * TILE + 1.1, side = new THREE.BoxGeometry(W, 1.3, W), u = side.attributes.uv;
  for (let i = 0; i < u.count; i++) u.setXY(i, u.getX(i) * 14, u.getY(i) * (i >= 8 && i < 16 ? 14 : 1.3));
  part(scene, side, mat({ map: brick }), 0, -0.68, 0);

  const grass = paint(g => {
    g.fillStyle = '#4fa63c'; g.fillRect(0, 0, 32, 32);
    for (let i = 0; i < 16; i++) oval(g, (i * 13) % 32, (i * 23) % 32, 3.5, 2.4, i % 2 ? '#5cb545' : '#459834');
  }, 32, 32, true);
  const field = new THREE.CircleGeometry(60, 24).rotateX(-Math.PI / 2), fu = field.attributes.uv;
  for (let i = 0; i < fu.count; i++) fu.setXY(i, fu.getX(i) * 40, fu.getY(i) * 40);
  part(scene, field, mat({ map: grass }), 0, -1.32, 0);

  const leaf = mat({ color: 0x2f8a3a }), trunk = mat({ color: 0x7a4a24 }), hill = mat({ color: 0x57a84a });
  const cone = loft([[0, 0, 0], [0.05, 1.1, 1.1], [1.3, 0.55, 0.55], [1.2, 0.8, 0.8], [2.6, 0, 0]], 7), stem = loft([[0, 0.2, 0.2], [0.8, 0.16, 0.16]], 6);
  for (let i = 0; i < 26; i++) {
    const a = i * 2.4, r = 13 + ((i * 7) % 11), s = 0.9 + ((i * 5) % 4) * 0.2, x = Math.cos(a) * r, z = Math.sin(a) * r;
    const t = [part(scene, stem, trunk, x, -1.32, z), part(scene, cone, leaf, x, -1.32 + 0.6 * s, z)];
    t.forEach(m => m.scale.setScalar(s)); trees.push(...t);
  }
  const mound = loft([[-1, 1, 1], [0.25, 0.9, 0.9], [0.7, 0.55, 0.55], [0.85, 0, 0]], 10);
  for (let i = 0; i < 9; i++) { const a = i * 0.7 + 0.2; part(scene, mound, hill, Math.cos(a) * 34, -1.4, Math.sin(a) * 34).scale.set(9 + (i % 3) * 3, 4 + (i % 4) * 1.6, 9); }

  // castle on the horizon
  const stone = mat({ map: brick, color: 0xe8e0f0 }), roof = mat({ color: 0xc8402f });
  const tower = (x, z, h, r) => { part(scene, loft([[0, r, r], [h, r, r], [h, r * 1.2, r * 1.2], [h + 0.5, r * 1.2, r * 1.2]], 8), stone, x, -1.4, z); part(scene, loft([[0, r * 1.35, r * 1.35], [r * 2.4, 0, 0]], 8), roof, x, h - 0.9, z); };
  tower(-5, -21, 6, 1.2); tower(1, -22, 9, 1.5); tower(6, -21, 5, 1.2); part(scene, new THREE.BoxGeometry(12, 5, 2), stone, 0.5, 0.6, -22);

  // sky: a painted 64x64 strip on the inside of a cylinder
  const sky = paint(g => {
    const r = g.createLinearGradient(0, 0, 0, 64); r.addColorStop(0, '#2f7be8'); r.addColorStop(0.62, '#9fd4ff'); r.addColorStop(1, '#9fd4ff'); g.fillStyle = r; g.fillRect(0, 0, 64, 64);
    for (const [x, y, k] of [[14, 27, 1], [44, 20, 0.8], [33, 35, 0.55]]) { oval(g, x, y + 1.6 * k, 9 * k, 2.6 * k, '#cfe6ff'); oval(g, x - 4 * k, y, 4 * k, 3 * k, '#fff'); oval(g, x + 1 * k, y - 2 * k, 5 * k, 4 * k, '#fff'); oval(g, x + 5 * k, y, 4 * k, 2.6 * k, '#fff'); }
  }, 64, 64, true);
  const cyl = new THREE.CylinderGeometry(70, 70, 90, 24, 1, true), cu = cyl.attributes.uv;
  for (let i = 0; i < cu.count; i++) cu.setXY(i, cu.getX(i) * 5, 0.02 + cu.getY(i) * 0.96);
  const sm = mat({ map: sky, unlit: true, double: true }); sm.uniforms.uFogRange = { value: new THREE.Vector2(900, 999) }; sm.depthWrite = false;
  const dome = part(scene, cyl, sm, 0, 14, 0); dome.renderOrder = -1; dome.frustumCulled = false;
  scene.background = new THREE.Color(0x2f7be8); // same as the top of the painted sky
  return trees;
}
