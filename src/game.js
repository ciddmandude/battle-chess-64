// Two-player chess on the battle board. rules.js decides what is legal; battle.js plays the scenes.
import * as THREE from 'three';
import { mat, paint, part, world } from './gfx.js';
import { buildStage, at, TILE } from './stage.js';
import { sfx, unlockAudio, audio } from './fx.js';
import { createBattle, V } from './battle.js';
import * as R from './rules.js';

const $ = id => document.getElementById(id), canvas = $('view');
const battle = createBattle(canvas);
const { scene, camera, orbit, walkTo, turn, wait, until, heading, show, fresh } = battle;
const trees = buildStage(scene);
orbit.enablePan = false; orbit.minDistance = 7; orbit.maxDistance = 20; orbit.maxPolarAngle = 1.35;

// Seen from Blue the files run left to right, a to h, with a1 a dark square.
const pos = (f, r) => at(7 - f, r), where = s => pos(s & 7, s >> 3), facing = side => (side === 'blue' ? 0 : Math.PI);
const title = side => (side === 'blue' ? 'Blue' : 'Red');

// ---------------- the game so far ----------------
let states, moves, keys, texts, over, options = []; // options: legal moves right now
const now = () => states.at(-1);
function begin() { states = [R.start()]; moves = []; keys = [R.key(now())]; texts = []; refresh(); }
function refresh() { over = R.result(now(), keys); options = over ? [] : R.legal(now()); }
function record(m) { texts.push(R.san(now(), m)); moves.push(m); states.push(R.play(now(), m)); keys.push(R.key(now())); refresh(); save(); }
const SAVE = 'battle-chess';
function save() { try { localStorage.setItem(SAVE, JSON.stringify(moves.map(m => [m.from, m.to, m.promo ?? '']))); } catch { /* private window: play on without saving */ } }
function restore() {
  begin();
  try {
    for (const [from, to, promo] of JSON.parse(localStorage.getItem(SAVE)) ?? []) { const m = find(from, to, promo); if (!m) break; record(m); }
  } catch { begin(); }
}
const find = (from, to, promo = '') => options.find(m => m.from === from && m.to === to && (m.promo ?? '') === promo);

// ---------------- pieces on the board ----------------
const cast = new Map(), spare = []; // cast: rules piece id -> animated piece
function actor(p) {
  if (!cast.has(p.id)) {
    const i = spare.findIndex(a => a.kind === p.type && a.side === p.color), a = i >= 0 ? spare.splice(i, 1)[0] : battle.make(p.type, p.color);
    fresh(a); a.t = Math.random() * a.clip.dur; cast.set(p.id, a);
  }
  return cast.get(p.id);
}
function sync() { // put everything exactly where the rules say it is
  battle.stop(); battle.stage(null, null, V(0, 0, 0), V(1, 0, 0));
  const { board, turn: side } = now(), here = new Set(board.filter(Boolean).map(p => p.id));
  for (const [id, a] of cast) if (!here.has(id)) { fresh(a); show(a, false); cast.delete(id); spare.push(a); }
  const checked = R.inCheck(now()) ? R.kingAt(now(), side) : -1;
  board.forEach((p, s) => {
    if (!p) return; const a = actor(p);
    if (a.name !== 'idle' || a.mood !== 'open' || !a.root.visible || a.speed !== 1) { fresh(a); a.t = Math.random() * a.clip.dur; }
    a.root.position.copy(where(s)); a.lastP = null; a.root.rotation.y = facing(p.color);
    if (s === checked) { a.mood = 'scared'; a.play(over ? 'surrendered' : 'guard', 0); if (over) { a.whiteFlag.visible = true; a.weapon.visible = false; } }
  });
}
const others = (...not) => [...cast.values()].filter(a => a.root.visible && !not.includes(a));
const hide = list => { list.forEach(a => show(a, false)); return () => list.forEach(a => show(a, true)); };

// ---------------- scenes ----------------
// Knights keep to the lines between squares, so they never walk through anyone.
function path(m) {
  const [f, r, F, K] = [m.from & 7, m.from >> 3, m.to & 7, m.to >> 3], df = F - f, dr = K - r;
  if (m.piece.type !== 'knight') return [where(m.to)];
  if (Math.abs(dr) === 2) return m.captured ? [pos(f + df / 2, r), pos(f + df / 2, r + dr / 2), where(m.to)] : [pos(f + df / 2, r), pos(f + df / 2, K), where(m.to)];
  return m.captured ? [pos(f, r + dr / 2), pos(f + df / 2, r + dr / 2), where(m.to)] : [pos(f, r + dr / 2), pos(F, r + dr / 2), where(m.to)];
}
function* travel(a, points, hurry) {
  if (!hurry) { let d = 0, p = a.root.position; for (const q of points) { d += p.distanceTo(q); p = q; } hurry = Math.min(2.6, Math.max(1, d / a.clips.walk.speed / 2.2)); }
  for (const q of points) { if (a.root.position.distanceTo(q) < 0.02) continue; yield* turn(a, heading(q.clone().sub(a.root.position)), 0.3, hurry, true); yield* walkTo(a, q, hurry); }
}
function* settle(a) { yield* turn(a, facing(a.side), 0.3, 1.6, true); a.play('idle', 0.15); }
function* animate(m) {
  const a = cast.get(m.piece.id), end = where(m.to), route = path(m);
  if (m.captured) {
    const b = cast.get(m.captured.id), spot = where(m.capSq);
    if (m.enPassant) route[0] = spot;
    const last = route.at(-2) ?? a.root.position.clone(), dir = spot.clone().sub(last).normalize();
    if ($('fights').checked) {
      battle.stage(a, b, spot, dir);
      const gap = Math.max(TILE, battle.range()), stop = spot.clone().addScaledVector(dir, -gap);
      a.mood = 'angry';
      yield* travel(a, last.distanceTo(spot) > gap + 0.02 ? [...route.slice(0, -1), stop] : route.slice(0, -1));
      yield* turn(a, heading(dir), 0.3, 1.4, true); a.play('idle', 0.12);
      // cut to the fight camera: clear the lane and everyone in front of it, the rest stay to watch
      const view = snapshot(), back = hide(others(a, b).filter(o => { const d = o.root.position.clone().sub(spot); return d.x * -dir.z + d.z * dir.x > -1.2 * TILE; }));
      yield* battle.duel(end);
      back(); view();
    } else {
      yield* travel(a, [...route.slice(0, -1), spot.clone().addScaledVector(dir, -0.9)]);
      battle.fx.poof(battle.middle(b)); sfx('poof'); show(b, false);
      yield* travel(a, [end], 1.4);
    }
  } else if (m.castle) {
    const rook = cast.get(now().board[m.castle.to].id), lane = m.from < 8 ? 0.54 : 6.46, [f0, f1] = [m.castle.from & 7, m.castle.to & 7];
    const tour = function* () { yield* travel(rook, [pos(f0, lane), pos(f1, lane), where(m.castle.to)]); yield* settle(rook); };
    yield battle.together((function* () { yield* travel(a, route); yield* settle(a); })(), tour());
  } else yield* travel(a, route);
  if (m.promo) {
    battle.fx.poof(battle.middle(a)); sfx('poof'); show(a, false);
    const q = actor(now().board[m.to]); q.root.position.copy(end); q.root.rotation.y = facing(q.side); q.lastP = null;
    yield wait(0.25); sfx('win'); q.play('victory', 0.1); yield until(() => q.name === 'idle');
  } else if (!m.castle) yield* settle(a);
  yield* outcome();
}
function* outcome() { // check, mate, and the change of sides
  const side = now().turn, s = R.kingAt(now(), side), king = cast.get(now().board[s].id);
  if (over?.winner) {
    const p = where(s), yaw = facing(side) + (side === 'blue' ? 0.35 : 0.35), off = (d, y) => p.clone().add(V(Math.sin(yaw) * d, y, Math.cos(yaw) * d));
    const view = snapshot(), from = off(3.9, 1.5), look = p.clone().setY(0.75);
    battle.stage(king, null, p, V(Math.sin(facing(side)), 0, Math.cos(facing(side))));
    const back = hide(others(king).filter(o => { const q = o.root.position, u = Math.max(0, Math.min(1, q.clone().sub(p).dot(off(1, 0).sub(p)) / 3.9)); return q.distanceTo(off(u * 3.9, 0)) < 1.25; }));
    battle.shot = { from, look, to: off(3.2, 1.25), look2: p.clone().setY(0.85), dur: 3.4 };
    yield wait(0.35); sfx('lose'); king.mood = 'scared'; king.play('surrender', 0.1);
    yield until(() => king.name === 'surrendered'); yield wait(1.6);
    battle.shot = null; back(); view(); battle.dropLoose(); sfx('win');
    for (const w of [...cast.values()].filter(o => o.side === over.winner)) { w.t = 0; w.play('victory', 0.1); w.t = Math.random() * 0.25; }
    yield wait(2.4);
  } else if (over) { yield wait(0.2); sfx('lose'); } else if (R.inCheck(now())) { sfx('check'); king.mood = 'scared'; king.play('alert', 0.05); yield wait(0.75); }
  if (!over) yield* swing();
}

// ---------------- cameras ----------------
const FOCUS = V(0, -0.9, 0), HOME = { radius: 17.4, phi: 0.7 };
function snapshot() { const p = camera.position.clone(), t = orbit.target.clone(); return () => { battle.shot = null; camera.position.copy(p); orbit.target.copy(t); orbit.update(); }; }
const homeTheta = side => (side === 'blue' ? Math.PI : 0);
function lookFrom({ radius, phi, theta }) { orbit.target.copy(FOCUS); camera.position.setFromSphericalCoords(radius, phi, theta).add(FOCUS); orbit.update(); }
const seat = () => ($('flip').checked && !over ? now().turn : view);
let view = 'blue'; // whose side the camera sits on
function sit() { view = seat(); lookFrom({ ...HOME, theta: homeTheta(view) }); }
function* swing() {
  const side = seat(); if (side === view) return; view = side;
  const s = new THREE.Spherical().setFromVector3(camera.position.clone().sub(orbit.target)), goal = homeTheta(side), d = Math.atan2(Math.sin(goal - s.theta), Math.cos(goal - s.theta)) || Math.PI; let t = 0;
  yield dt => { t = Math.min(1, t + dt / 1.1); const k = t * t * (3 - 2 * t); lookFrom({ radius: s.radius, phi: s.phi, theta: s.theta + d * k }); return t >= 1; };
}

// ---------------- playing a move ----------------
let busy = false, chosen = -1, cursor = -1, hover = -1;
function commit(m) {
  unpick(); record(m); busy = true; paintBoard(); report();
  battle.run((function* () { yield* animate(m); finish(); })());
}
function finish() { window.chess?.onFinish?.(); busy = false; sync(); if (seat() !== view || battleCameraAstray()) sit(); paintBoard(); report(); }
const battleCameraAstray = () => camera.position.distanceTo(FOCUS) < 6.5 || orbit.target.distanceTo(FOCUS) > 0.5;
function skip() { if (busy) finish(); }
function choose(s) {
  if (busy || s < 0) return;
  const mine = options.filter(m => m.from === chosen && m.to === s);
  if (chosen >= 0 && mine.length) { if (!mine[0].promo) return commit(mine[0]); return promote(mine); }
  if (s !== chosen && now().board[s]?.color === now().turn && !over) { chosen = s; sfx('step'); } else chosen = -1;
  paintBoard();
}
function unpick() { chosen = -1; }
function promote(list) {
  const d = $('promo'); d.querySelector('div').replaceChildren(...R.PROMOTIONS.map(k => { const b = document.createElement('button'); b.textContent = k[0].toUpperCase() + k.slice(1); b.onclick = () => { d.close(); commit(list.find(m => m.promo === k)); }; return b; }));
  d.showModal();
}
function undo() {
  if (!moves.length) return; busy = false;
  states.pop(); moves.pop(); keys.pop(); texts.pop(); refresh(); save(); unpick(); sync(); sit(); paintBoard(); report();
}
function newGame() { busy = false; begin(); save(); unpick(); view = 'blue'; sync(); sit(); paintBoard(); report(); }

// ---------------- markers on the squares ----------------
const disc = paint(g => { g.fillStyle = '#fff'; g.beginPath(); g.arc(16, 16, 6.5, 0, 7); g.fill(); });
const ring = paint(g => { g.strokeStyle = '#fff'; g.lineWidth = 3.6; g.beginPath(); g.arc(16, 16, 13, 0, 7); g.stroke(); });
const frame = paint(g => { g.strokeStyle = '#fff'; g.lineWidth = 4; g.strokeRect(3, 3, 26, 26); });
const tile = new THREE.PlaneGeometry(TILE, TILE).rotateX(-Math.PI / 2), marks = [];
const LOOK = { last: [null, 0xffd84a, 0.34], chosen: [null, 0xffd21f, 0.75], check: [null, 0xff2a1a, 0.62], move: [disc, 0x2fe06a, 0.95], take: [ring, 0xff3020, 0.95], hover: [frame, 0xffffff, 0.85] };
const looks = Object.fromEntries(Object.entries(LOOK).map(([k, [map, color, opacity]]) => [k, mat({ map, color, opacity, transparent: true, unlit: true, offset: true })]));
function mark(s, kind) { let m = marks.find(x => !x.visible); if (!m) { m = part(scene, tile, looks[kind]); marks.push(m); } m.visible = true; m.material = looks[kind]; m.renderOrder = kind === 'hover' ? 2 : 1; m.position.copy(where(s)).setY(0.008); }
function paintBoard() {
  marks.forEach(m => (m.visible = false));
  const last = moves.at(-1); if (last) for (const s of [last.from, last.to]) if (s !== chosen) mark(s, 'last');
  if (busy) return;
  if (R.inCheck(now())) mark(R.kingAt(now(), now().turn), 'check');
  if (chosen >= 0) { mark(chosen, 'chosen'); for (const s of new Set(options.filter(m => m.from === chosen).map(m => m.to))) mark(s, options.some(m => m.from === chosen && m.to === s && m.captured) ? 'take' : 'move'); }
  const h = cursor >= 0 ? cursor : hover; if (h >= 0 && h !== chosen) mark(h, 'hover');
}

// ---------------- words around the board ----------------
const GLYPH = { queen: '♛', rook: '♜', bishop: '♝', knight: '♞', pawn: '♟' }, WORTH = Object.keys(GLYPH);
function report() {
  const st = now(), check = R.inCheck(st), side = st.turn;
  $('say').textContent = over ? (over.winner ? `Checkmate! ${title(over.winner)} wins` : 'Draw') : `${title(side)} to move${check ? ': check!' : ''}`;
  $('chip').className = over && !over.winner ? 'none' : (over?.winner ?? side);
  $('log').replaceChildren(...texts.flatMap((t, i) => { if (i % 2) return [' ' + t]; const b = document.createElement('b'); b.textContent = i / 2 + 1 + '.'; return [b, ' ' + t]; }));
  $('log').scrollLeft = 1e6;
  for (const [id, c] of [['lostRed', 'red'], ['lostBlue', 'blue']]) {
    const gone = moves.filter(m => m.captured?.color === c).map(m => m.captured.type).sort((a, b) => WORTH.indexOf(a) - WORTH.indexOf(b));
    $(id).textContent = gone.map(k => GLYPH[k] + '\uFE0E').join(''); $(id).setAttribute('aria-label', gone.length ? `${title(c)} has lost: ${gone.join(', ')}` : '');
  }
  $('undo').disabled = !moves.length; $('skip').hidden = !busy;
  $('end').hidden = !over || busy;
  if (over) { $('end').querySelector('h1').textContent = over.winner ? `${title(over.winner)} wins!` : 'Draw'; $('end').querySelector('p').textContent = over.winner ? 'Checkmate' : over.over[0].toUpperCase() + over.over.slice(1); }
}

// ---------------- mouse, touch and keyboard ----------------
const ray = new THREE.Raycaster(), floor = new THREE.Plane(V(0, 1, 0), 0);
function under(e) { // the square meant by a click: a tall piece may stand in front of the square behind it
  const b = canvas.getBoundingClientRect(), hit = V();
  ray.setFromCamera(new THREE.Vector2(((e.clientX - b.left) / b.width) * 2 - 1, 1 - ((e.clientY - b.top) / b.height) * 2), camera);
  const list = now().board.map((p, s) => { const a = p && cast.get(p.id), h = a?.root.visible ? ray.intersectObject(a.root, true)[0] : null; return h && { s, d: h.distance }; }).filter(Boolean).sort((p, q) => p.d - q.d).map(h => h.s);
  if (ray.ray.intersectPlane(floor, hit)) { const f = 7 - Math.floor(hit.x / TILE + 4), r = Math.floor(hit.z / TILE + 4); if (f >= 0 && f < 8 && r >= 0 && r < 8) list.push(r * 8 + f); }
  const target = chosen >= 0 && list.find(s => options.some(m => m.from === chosen && m.to === s));
  if (typeof target === 'number') return target;
  return list.find(s => now().board[s]?.color === now().turn) ?? list[0] ?? -1;
}
let press = null;
canvas.addEventListener('pointerdown', e => (press = e.button === 0 ? [e.clientX, e.clientY] : null));
canvas.addEventListener('pointerup', e => { const p = press; press = null; if (!p || Math.hypot(e.clientX - p[0], e.clientY - p[1]) > 7) return; cursor = -1; const s = busy ? -1 : under(e); if (s < 0) { unpick(); paintBoard(); } else choose(s); });
canvas.addEventListener('pointermove', e => {
  if (busy || press || e.pointerType === 'touch') return;
  const s = under(e), use = s >= 0 && options.some(m => m.from === s || (m.from === chosen && m.to === s)) ? s : -1;
  canvas.style.cursor = use >= 0 ? 'pointer' : ''; if (use !== hover || cursor >= 0) { hover = use; cursor = -1; paintBoard(); }
});
canvas.addEventListener('pointerleave', () => { hover = -1; paintBoard(); });
canvas.addEventListener('keydown', e => {
  const d = { ArrowUp: [0, 1], ArrowDown: [0, -1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }[e.key];
  if (e.key === ' ' && busy) skip();
  else if (busy) return;
  else if (d) {
    const k = view === 'blue' ? 1 : -1;
    if (cursor < 0) cursor = R.kingAt(now(), now().turn);
    else cursor = Math.min(7, Math.max(0, (cursor & 7) + d[0] * k)) + 8 * Math.min(7, Math.max(0, (cursor >> 3) + d[1] * k));
    paintBoard();
  } else if (e.key === 'Enter' || e.key === ' ') choose(cursor); else if (e.key === 'Escape') { unpick(); paintBoard(); } else return;
  e.preventDefault();
});
addEventListener('pointerdown', unlockAudio); addEventListener('keydown', unlockAudio);
$('skip').onclick = skip; $('undo').onclick = undo; $('again').onclick = newGame;
$('new').onclick = () => (moves.length && !over ? $('sure').showModal() : newGame());
$('sure').querySelectorAll('button').forEach(b => (b.onclick = () => { $('sure').close(); if (b.value === 'yes') newGame(); }));
$('flip').onchange = () => { if (!busy) sit(); };
$('snd').onchange = e => (audio.on = e.target.checked);
$('res').onchange = e => { battle.screen.lines = +e.target.value; world.uDither.value = e.target.value === '0' ? 0 : 1; };

// ---------------- frame ----------------
function step(dt) {
  battle.step(dt, [...cast.values()]);
  for (const t of trees) t.visible = Math.hypot(t.position.x - camera.position.x, t.position.z - camera.position.z) > 3.2;
}
restore(); sync(); sit(); paintBoard(); report();
battle.loop(step);

window.chess = { looks, battle, R, cast, step, skip, undo, newGame, commit, choose, sync, sit, now, find, where, load(fen) { states = [R.fromFen(fen)]; moves = []; keys = [R.key(now())]; texts = []; refresh(); busy = false; unpick(); sync(); sit(); paintBoard(); report(); },
  get busy() { return busy; }, get over() { return over; }, get texts() { return texts; }, get options() { return options; },
  go(t) { const m = find(R.square(t.slice(0, 2)), R.square(t.slice(2, 4)), { q: 'queen', r: 'rook', b: 'bishop', n: 'knight' }[t[4]] ?? ''); if (!m) throw Error('illegal ' + t); commit(m); } };

// Debug: chess.film(fen, 'e4d5', [0.5, 1, ...]) lays out frames of one move as a picture.
chess.film = (jobs, { cols = 4, w = 300, h = 212 } = {}) => {
  battle.paused = true; const n = jobs.reduce((k, j) => k + j[2].length, 0), c = document.createElement('canvas'), g = c.getContext('2d'); let i = 0;
  c.id = 'film'; c.width = cols * w; c.height = Math.ceil(n / cols) * h; c.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;object-fit:contain;background:#223;z-index:5';
  battle.renderer.setPixelRatio(1); battle.renderer.setSize(w, h, false);
  for (const [fen, go, times] of jobs) {
    chess.load(fen); chess.go(go); let t = 0;
    for (const T of times) { while (t < T - 1e-6) { step(1 / 30); t += 1 / 30; } battle.draw(w, h); g.drawImage(canvas, (i % cols) * w, Math.floor(i / cols) * h); g.font = '13px sans-serif'; g.fillStyle = '#fff'; g.fillText(go + ' ' + T + (busy ? '' : ' done'), (i % cols) * w + 5, Math.floor(i / cols) * h + 15); i++; }
  }
  $('film')?.remove(); document.body.append(c); battle.fit();
};
