// Writes files posted by tools/export.js into ./godot. Local only.
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const base = path.resolve('godot');
http.createServer((q, r) => {
  r.setHeader('Access-Control-Allow-Origin', 'http://localhost:5178'); r.setHeader('Access-Control-Allow-Headers', '*');
  if (q.method !== 'POST') return r.end();
  const f = path.resolve(base, '.' + decodeURIComponent(q.url)), parts = [];
  if (!f.startsWith(base + path.sep)) { r.statusCode = 403; return r.end(); }
  q.on('data', d => parts.push(d)).on('end', () => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, Buffer.concat(parts)); r.end('ok'); });
}).listen(5190, '127.0.0.1', () => console.log('ready'));
