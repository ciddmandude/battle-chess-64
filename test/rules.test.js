import test from 'node:test';
import assert from 'node:assert/strict';
import * as R from '../src/rules.js';

const perft = (st, d) => { const m = R.legal(st); return d === 1 ? m.length : m.reduce((n, x) => n + perft(R.play(st, x), d - 1), 0); };
// Published move counts: any slip in castling, en passant, promotion or pins changes them.
for (const [label, fen, depth, nodes] of [
  ['start', 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1', 4, 197281],
  ['castling and pins', 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1', 3, 97862],
  ['en passant pins', '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', 4, 43238],
  ['promotions', 'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1', 3, 9467],
  ['mixed', 'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8', 3, 62379],
]) test('move count: ' + label, () => assert.equal(perft(R.fromFen(fen), depth), nodes));

const go = (moves, st = R.start()) => { const keys = [R.key(st)], text = []; for (const mv of moves.split(' ')) { const m = R.legal(st).find(x => R.name(x.from) + R.name(x.to) + (x.promo ? { queen: 'q', knight: 'n', rook: 'r', bishop: 'b' }[x.promo] : '') === mv); assert.ok(m, 'illegal ' + mv); text.push(R.san(st, m)); st = R.play(st, m); keys.push(R.key(st)); } return { st, keys, text }; };
test('checkmate', () => { const g = go('f2f3 e7e5 g2g4 d8h4'); assert.deepEqual(R.result(g.st, g.keys), { over: 'checkmate', winner: 'red' }); assert.equal(g.text.at(-1), 'Qh4#'); });
test('stalemate', () => assert.equal(R.result(R.fromFen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1')).over, 'stalemate'));
test('threefold repetition', () => { const g = go('g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8'); assert.match(R.result(g.st, g.keys).over, /three times/); assert.equal(R.result(g.st, g.keys.slice(4)), null); });
test('fifty moves', () => assert.match(R.result(R.fromFen('7k/8/8/8/8/8/R7/K7 w - - 100 80')).over, /fifty/));
test('too few pieces', () => { assert.match(R.result(R.fromFen('7k/8/8/8/8/8/N7/K7 w - - 0 1')).over, /not enough/); assert.equal(R.result(R.fromFen('7k/8/8/8/8/8/P7/K7 w - - 0 1')), null); });
test('notation', () => { assert.deepEqual(go('e2e4 d7d5 e4d5 d8d5 b1c3 d5a5 g1f3 g8f6 f1e2 b8c6 e1g1').text.slice(2), ['exd5', 'Qxd5', 'Nc3', 'Qa5', 'Nf3', 'Nf6', 'Be2', 'Nc6', 'O-O']); assert.equal(R.san(R.fromFen('k7/8/8/8/8/8/K7/R6R w - - 0 1'), R.legal(R.fromFen('k7/8/8/8/8/8/K7/R6R w - - 0 1')).find(m => m.from === 0 && m.to === 3)), 'Rad1'); });
