// Chess rules. States are never modified; play() returns a new one.
// Squares are 0..63 = rank * 8 + file (a1 = 0). Colours: 'blue' moves first (white), 'red' second.
const FILES = 'abcdefgh', BACK = ['rook', 'knight', 'bishop', 'queen', 'king', 'bishop', 'knight', 'rook'];
const LETTER = { pawn: '', knight: 'N', bishop: 'B', rook: 'R', queen: 'Q', king: 'K' };
const DIAG = [[1, 1], [1, -1], [-1, 1], [-1, -1]], LINE = [[1, 0], [-1, 0], [0, 1], [0, -1]];
const HOP = [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]];
const SLIDE = { bishop: DIAG, rook: LINE, queen: [...DIAG, ...LINE] };
export const PROMOTIONS = ['queen', 'rook', 'bishop', 'knight'];
export const other = c => (c === 'blue' ? 'red' : 'blue');
export const name = s => FILES[s & 7] + ((s >> 3) + 1);
export const square = n => FILES.indexOf(n[0]) + (n[1] - 1) * 8;
const step = (s, df, dr) => { const f = (s & 7) + df, r = (s >> 3) + dr; return f < 0 || f > 7 || r < 0 || r > 7 ? -1 : r * 8 + f; };

let nextId = 1;
const piece = (color, type) => ({ id: nextId++, color, type });
export function start() {
  const board = Array(64).fill(null);
  for (let f = 0; f < 8; f++) { board[f] = piece('blue', BACK[f]); board[8 + f] = piece('blue', 'pawn'); board[48 + f] = piece('red', 'pawn'); board[56 + f] = piece('red', BACK[f]); }
  return { board, turn: 'blue', castle: 'KQkq', ep: -1, half: 0, full: 1 };
}
export function fromFen(fen) {
  const [rows, turn, castle, ep, half = 0, full = 1] = fen.split(' '), board = Array(64).fill(null), T = { p: 'pawn', n: 'knight', b: 'bishop', r: 'rook', q: 'queen', k: 'king' };
  rows.split('/').forEach((row, i) => { let f = 0; for (const ch of row) { if (+ch) f += +ch; else board[(7 - i) * 8 + f++] = piece(ch < 'a' ? 'blue' : 'red', T[ch.toLowerCase()]); } });
  return { board, turn: turn === 'w' ? 'blue' : 'red', castle: castle === '-' ? '' : castle, ep: ep === '-' ? -1 : square(ep), half: +half, full: +full };
}

export function attacked(board, s, by) {
  const is = (q, ...types) => q >= 0 && board[q]?.color === by && types.includes(board[q].type);
  const dr = by === 'blue' ? -1 : 1;
  if (is(step(s, 1, dr), 'pawn') || is(step(s, -1, dr), 'pawn')) return true;
  if (HOP.some(([a, b]) => is(step(s, a, b), 'knight'))) return true;
  for (const [dirs, type] of [[DIAG, 'bishop'], [LINE, 'rook']]) for (const [a, b] of dirs) {
    let q = step(s, a, b); if (is(q, 'king')) return true;
    while (q >= 0 && !board[q]) q = step(q, a, b);
    if (is(q, type, 'queen')) return true;
  }
  return false;
}
export const kingAt = (st, c) => st.board.findIndex(p => p?.type === 'king' && p.color === c);
export const inCheck = (st, c = st.turn) => attacked(st.board, kingAt(st, c), other(c));

function pseudo(st) {
  const { board, turn } = st, out = [], up = turn === 'blue' ? 1 : -1;
  const add = (from, to, more) => out.push({ from, to, piece: board[from], captured: board[to], capSq: board[to] ? to : -1, ...more });
  board.forEach((p, s) => {
    if (p?.color !== turn) return;
    if (p.type === 'pawn') {
      const push = (to, more) => { if (to >> 3 === (turn === 'blue' ? 7 : 0)) for (const promo of PROMOTIONS) add(s, to, { ...more, promo }); else add(s, to, more); };
      const one = step(s, 0, up);
      if (!board[one]) { push(one); const two = step(s, 0, 2 * up); if (s >> 3 === (turn === 'blue' ? 1 : 6) && !board[two]) add(s, two, { double: true }); }
      for (const d of [-1, 1]) {
        const q = step(s, d, up); if (q < 0) continue;
        if (board[q] && board[q].color !== turn) push(q);
        else if (q === st.ep) { const c = step(s, d, 0); add(s, q, { captured: board[c], capSq: c, enPassant: true }); }
      }
    } else if (SLIDE[p.type]) for (const [a, b] of SLIDE[p.type]) {
      let q = step(s, a, b); while (q >= 0 && !board[q]) { add(s, q); q = step(q, a, b); }
      if (q >= 0 && board[q].color !== turn) add(s, q);
    } else for (const [a, b] of p.type === 'knight' ? HOP : SLIDE.queen) { const q = step(s, a, b); if (q >= 0 && board[q]?.color !== turn) add(s, q); }
  });
  const home = turn === 'blue' ? 0 : 56, foe = other(turn), safe = (...q) => q.every(f => !attacked(board, home + f, foe)), empty = (...q) => q.every(f => !board[home + f]);
  const [K, Q] = turn === 'blue' ? 'KQ' : 'kq';
  if (st.castle.includes(K) && empty(5, 6) && safe(4, 5, 6)) add(home + 4, home + 6, { castle: { from: home + 7, to: home + 5 } });
  if (st.castle.includes(Q) && empty(1, 2, 3) && safe(4, 3, 2)) add(home + 4, home + 2, { castle: { from: home, to: home + 3 } });
  return out;
}
const RIGHTS = { 0: 'Q', 4: 'KQ', 7: 'K', 56: 'q', 60: 'kq', 63: 'k' };
export function play(st, m) {
  const board = st.board.slice();
  if (m.capSq >= 0) board[m.capSq] = null;
  board[m.from] = null; board[m.to] = m.promo ? piece(m.piece.color, m.promo) : m.piece;
  if (m.castle) { board[m.castle.to] = board[m.castle.from]; board[m.castle.from] = null; }
  let castle = st.castle; for (const s of [m.from, m.to]) for (const r of RIGHTS[s] ?? '') castle = castle.replace(r, '');
  return { board, castle, turn: other(st.turn), ep: m.double ? (m.from + m.to) / 2 : -1, half: m.piece.type === 'pawn' || m.captured ? 0 : st.half + 1, full: st.full + (st.turn === 'red' ? 1 : 0) };
}
export const legal = st => pseudo(st).filter(m => !inCheck(play(st, m), st.turn));

export function key(st) {
  const ep = st.ep >= 0 && legal(st).some(m => m.enPassant) ? st.ep : '';
  return st.board.map(p => (p ? (p.color === 'blue' ? 'b' : 'r') + (LETTER[p.type] || 'P') : '.')).join('') + st.turn + st.castle + ep;
}
function bareKings(st) { // neither side can possibly mate
  const rest = st.board.map((p, s) => p && { ...p, shade: ((s & 7) + (s >> 3)) % 2 }).filter(p => p && p.type !== 'king');
  return rest.length === 0 || (rest.length === 1 && ['bishop', 'knight'].includes(rest[0].type)) || (rest.every(p => p.type === 'bishop') && new Set(rest.map(p => p.shade)).size === 1);
}
// history: every earlier position's key, including this one
export function result(st, history = []) {
  if (!legal(st).length) return inCheck(st) ? { over: 'checkmate', winner: other(st.turn) } : { over: 'stalemate' };
  if (bareKings(st)) return { over: 'not enough pieces left to win' };
  if (st.half >= 100) return { over: 'fifty moves without a capture or pawn move' };
  const now = history.at(-1); if (now && history.filter(k => k === now).length >= 3) return { over: 'the same position three times' };
  return null;
}
export function san(st, m) {
  let s;
  if (m.castle) s = m.to > m.from ? 'O-O' : 'O-O-O';
  else {
    const rivals = legal(st).filter(o => o.to === m.to && o.from !== m.from && o.piece.type === m.piece.type && m.piece.type !== 'pawn');
    const n = name(m.from), file = rivals.some(o => (o.from & 7) === (m.from & 7)), rank = rivals.some(o => o.from >> 3 === m.from >> 3);
    const from = m.piece.type === 'pawn' ? (m.captured ? n[0] : '') : !rivals.length ? '' : !file ? n[0] : !rank ? n[1] : n;
    s = LETTER[m.piece.type] + from + (m.captured ? 'x' : '') + name(m.to) + (m.promo ? '=' + LETTER[m.promo] : '');
  }
  const after = play(st, m); return s + (inCheck(after) ? (legal(after).length ? '+' : '#') : '');
}
