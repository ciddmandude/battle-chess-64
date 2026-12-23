// N64-style rendering: per-vertex lighting, 3-point texture filtering, 5-bit dithered colour.
import * as THREE from 'three';
THREE.ColorManagement.enabled = false; // work directly in display colour, like the console did

export const world = {
  uLight: { value: new THREE.Vector3(1, 1, 1).normalize() },
  uFog: { value: new THREE.Color(0x9fd4ff) },
  uFogRange: { value: new THREE.Vector2(16, 46) },
  uDither: { value: 1 },
};

const DITHER = `
uniform float uDither;
float bayer2(vec2 a){ a = floor(a); return fract(a.x / 2. + a.y * a.y * .75); }
vec3 crush(vec3 c){
  float d = bayer2(.5 * gl_FragCoord.xy) * .25 + bayer2(gl_FragCoord.xy);
  return mix(c, floor(c * 31. + d) / 31., uDither);
}`;

const VERT = `
uniform vec3 uLight; uniform float uAmbient; uniform float uUnlit;
varying vec2 vUv; varying vec4 vShade; varying float vDepth;
void main(){
  vUv = uv;
  vec3 n = normalize(mat3(modelMatrix) * normal);
  float l = mix(uAmbient + (1. - uAmbient) * max(dot(n, uLight), 0.), 1., uUnlit);
  vShade = vec4(vec3(l), 1.);
  #ifdef USE_COLOR_ALPHA
    vShade *= color;
  #elif defined(USE_COLOR)
    vShade.rgb *= color;
  #endif
  vec4 mv = modelViewMatrix * vec4(position, 1.);
  vDepth = -mv.z;
  gl_Position = projectionMatrix * mv;
}`;

const FRAG = `
uniform vec3 uColor; uniform float uOpacity; uniform float uFlash; uniform float uCut;
uniform vec3 uFog; uniform vec2 uFogRange; uniform sampler2D uMap; uniform vec2 uSize;
varying vec2 vUv; varying vec4 vShade; varying float vDepth;
${DITHER}
vec4 tex3(vec2 uv){ // the N64 blends three texels, not four
  vec2 o = fract(uv * uSize - .5);
  o -= step(1., o.x + o.y);
  vec4 a = texture2D(uMap, uv - o / uSize);
  vec4 b = texture2D(uMap, uv - vec2(o.x - sign(o.x), o.y) / uSize);
  vec4 c = texture2D(uMap, uv - vec2(o.x, o.y - sign(o.y)) / uSize);
  return a + abs(o.x) * (b - a) + abs(o.y) * (c - a);
}
void main(){
  vec4 c = vec4(uColor, uOpacity) * vShade;
  #ifdef TEXTURED
    c *= tex3(vUv);
  #endif
  if (c.a < uCut) discard;
  c.rgb = mix(c.rgb, vec3(1.), uFlash);
  c.rgb = mix(c.rgb, uFog, clamp((vDepth - uFogRange.x) / (uFogRange.y - uFogRange.x), 0., 1.));
  gl_FragColor = vec4(crush(c.rgb), c.a);
}`;

const NO_FLASH = { value: 0 };
export function mat(o = {}) {
  const img = o.map?.image;
  return new THREE.ShaderMaterial({
    vertexShader: VERT, fragmentShader: FRAG,
    defines: o.map ? { TEXTURED: 1 } : {},
    vertexColors: !!o.vcol, transparent: !!o.transparent, depthWrite: !o.transparent,
    side: o.double ? THREE.DoubleSide : THREE.FrontSide,
    blending: o.add ? THREE.AdditiveBlending : THREE.NormalBlending,
    polygonOffset: !!o.offset, polygonOffsetFactor: -2, polygonOffsetUnits: -2,
    uniforms: {
      ...world,
      uColor: { value: new THREE.Color(o.color ?? 0xffffff) },
      uOpacity: { value: o.opacity ?? 1 }, uCut: { value: o.cut ?? 0 },
      uAmbient: { value: o.ambient ?? 0.5 }, uUnlit: { value: o.unlit ? 1 : 0 },
      uFlash: o.flash ?? NO_FLASH,
      uMap: { value: o.map ?? null },
      uSize: { value: new THREE.Vector2(img?.width ?? 1, img?.height ?? 1) },
    },
  });
}

// Smooth normals by position; the outline stays faceted. flat=true keeps hard edges.
function finish(pos, uv, idx, flat) {
  let g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  g.setIndex(idx);
  if (flat) { g = g.toNonIndexed(); g.computeVertexNormals(); return g; }
  g.computeVertexNormals();
  const p = g.attributes.position, n = g.attributes.normal, sums = new Map();
  const key = i => `${p.getX(i).toFixed(4)},${p.getY(i).toFixed(4)},${p.getZ(i).toFixed(4)}`;
  const v = new THREE.Vector3();
  for (let i = 0; i < p.count; i++) {
    const k = key(i); if (!sums.has(k)) sums.set(k, new THREE.Vector3());
    sums.get(k).add(v.fromBufferAttribute(n, i));
  }
  for (let i = 0; i < p.count; i++) { v.copy(sums.get(key(i))).normalize(); n.setXYZ(i, v.x, v.y, v.z); }
  return g;
}

// Stack of oval rings: [h, rx, rz, offsetX, offsetZ]. axis 'y' stacks upward, 'z' stacks forward.
// face: {y, h, a} wraps a decal over the front: centre height, half height, half angle (radians).
export function loft(rings, sides = 8, { axis = 'y', flat = false, face = null, tile = null, crop = false } = {}) {
  const pos = [], uv = [], idx = [], W = sides + 1;
  for (const [h, rx, rz, ox = 0, oz = 0] of rings) for (let i = 0; i <= sides; i++) {
    const a = -Math.PI + (2 * Math.PI * i) / sides;
    const x = (i === sides ? 0 : Math.sin(a)) * rx + ox, z = Math.cos(a) * rz + oz;
    axis === 'y' ? pos.push(x, h, z) : pos.push(x, z, h);
    tile ? uv.push((a / (2 * Math.PI)) * tile[0], h * tile[1]) : face ? uv.push(0.5 + a / (2 * face.a), 0.5 + (h - face.y) / (2 * face.h))
         : uv.push(0.5 + Math.sin(a) * 0.5, 0.5 + Math.cos(a) * 0.5);
  }
  for (let j = 0; j < rings.length - 1; j++) for (let i = 0; i < sides; i++) {
    const a = j * W + i, b = a + 1, c = a + W, d = c + 1;
    const lo = rings[j][1] > 0, hi = rings[j + 1][1] > 0;
    if (crop && [a, b, c, d].every(k => uv[k * 2] <= 0 || uv[k * 2] >= 1)) continue; // decal shells only need their front
    const tri = (p, q, r) => axis === 'y' ? idx.push(p, q, r) : idx.push(p, r, q);
    if (lo) tri(a, b, d);
    if (hi) tri(a, d, c);
  }
  return finish(pos, uv, idx, flat);
}
export function ball(rx, ry, rz, sides = 8, rows = 5, opts) {
  const r = [];
  for (let j = 0; j <= rows; j++) {
    const t = (Math.PI * j) / rows, s = j === 0 || j === rows ? 0 : Math.sin(t);
    r.push([-Math.cos(t) * ry, rx * s, rz * s]);
  }
  return loft(r, sides, opts);
}
// open ring of points, for crowns
export function crown(r, h, n, flare = 1.12) {
  const pos = [], uv = [], idx = [];
  for (let i = 0; i <= n * 2; i++) {
    const a = (i * Math.PI) / n, top = i % 2 ? h * 0.42 : h, k = r * (i % 2 ? 1.02 : flare);
    pos.push(Math.sin(a) * r, 0, Math.cos(a) * r, Math.sin(a) * k, top, Math.cos(a) * k); uv.push(0, 0, 0, 1);
    if (i < n * 2) { const b = i * 2; idx.push(b, b + 2, b + 3, b, b + 3, b + 1); }
  }
  return finish(pos, uv, idx, true); // crowns keep hard edges
}
export const box = (x, y, z) => new THREE.BoxGeometry(x, y, z);

export function part(parent, geo, material, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0) {
  const m = new THREE.Mesh(geo, material);
  m.position.set(x, y, z); m.rotation.set(rx, ry, rz); parent.add(m); return m;
}
export function joint(parent, x = 0, y = 0, z = 0) {
  const g = new THREE.Group(); g.position.set(x, y, z); parent.add(g); return g;
}
export function triangles(obj) {
  let n = 0;
  obj.traverse(o => { if (o.isMesh) n += (o.geometry.index ?? o.geometry.attributes.position).count / 3; });
  return n;
}

// ---- 32x32 textures, painted large and shrunk so they come out soft ----
export function paint(draw, w = 32, h = 32, repeat = false) {
  const S = 8, big = document.createElement('canvas'), c = document.createElement('canvas');
  big.width = w * S; big.height = h * S; c.width = w; c.height = h;
  const g = big.getContext('2d'); g.scale(S, S); draw(g);
  const s = c.getContext('2d'); s.imageSmoothingQuality = 'high'; s.drawImage(big, 0, 0, w, h);
  const t = new THREE.CanvasTexture(c);
  t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false;
  t.wrapS = t.wrapT = repeat ? THREE.RepeatWrapping : THREE.ClampToEdgeWrapping;
  return t;
}
export const oval = (g, x, y, rx, ry, fill, rot = 0) => {
  g.fillStyle = fill; g.beginPath(); g.ellipse(x, y, rx, ry, rot, 0, 7); g.fill();
};
// soft hotspot upper right, darker lower left; fades out before the border so the edge colour can spread
export const sheen = (g, light, dark, x = 23, y = 9, r = 6) => {
  for (const [cx, cy, cr, col, k] of [[32 - x, 32 - y, r * 1.5, dark, 0.45], [x, y, r, light, 0.95]]) {
    const q = g.createRadialGradient(cx, cy, 0, cx, cy, cr); q.addColorStop(0, col); q.addColorStop(0.25, col); q.addColorStop(1, col + '00');
    g.globalAlpha = k; g.fillStyle = q; g.fillRect(cx - cr, cy - cr, cr * 2, cr * 2);
  }
  g.globalAlpha = 1;
};
export const line = (g, w, color, ...p) => {
  g.strokeStyle = color; g.lineWidth = w; g.lineCap = g.lineJoin = 'round'; g.beginPath();
  p.forEach(([x, y], i) => i ? g.lineTo(x, y) : g.moveTo(x, y)); g.stroke();
};

// ---- low-resolution output, stretched softly to the window ----
export class Screen {
  constructor(renderer) {
    this.r = renderer; this.lines = 240;
    this.rt = new THREE.WebGLRenderTarget(320, 240, { samples: 4 });
    this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({
      uniforms: { t: { value: this.rt.texture } }, depthTest: false,
      vertexShader: 'varying vec2 u; void main(){ u = uv; gl_Position = vec4(position.xy, 0., 1.); }',
      fragmentShader: 'uniform sampler2D t; varying vec2 u; void main(){ gl_FragColor = vec4(texture2D(t, u).rgb, 1.); }',
    }));
  }
  render(scene, camera, w, h) {
    const H = Math.min(this.lines || h, h), W = Math.round((H * w) / h);
    if (this.rt.width !== W || this.rt.height !== H) this.rt.setSize(W, H);
    camera.aspect = w / h; camera.updateProjectionMatrix();
    this.r.setRenderTarget(this.rt); this.r.render(scene, camera);
    this.r.setRenderTarget(null); this.r.render(this.quad, this.cam);
  }
}
