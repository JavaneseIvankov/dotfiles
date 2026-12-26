import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { hostname, tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../scripts/activity.sh', import.meta.url)), host = hostname();

// A server that knows as much of ActivityWatch as the script uses, and never the real one.
async function world(t, buckets = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'activity-')), asked = [];
  let next = 100;
  mkdirSync(join(dir, 'dotfiles-shell/days'), { recursive: true });
  const server = createServer((request, response) => {
    let body = '';
    request.on('data', (part) => { body += part; });
    request.on('end', () => {
      const url = new URL(request.url, 'http://x'), [, , , , id, events, event] = url.pathname.split('/'), bucket = buckets[decodeURIComponent(id || '')];
      const answer = (code, value) => { response.writeHead(code, { 'Content-Type': 'application/json' }); response.end(code === 304 ? undefined : JSON.stringify(value)); };
      asked.push(`${request.method} ${url.pathname.slice(15)}`);
      if (request.method === 'GET' && !id) return answer(200, Object.fromEntries(Object.entries(buckets).map(([name, one]) => [name, { id: name, type: one.type, hostname: one.hostname }])));
      if (request.method === 'POST' && !events) { if (bucket) return answer(304); buckets[id] = { ...JSON.parse(body), events: [] }; return answer(200, null); }
      if (!bucket) return answer(404, {});
      if (request.method === 'DELETE') { bucket.events = bucket.events.filter((one) => one.id !== Number(event)); return answer(200, null); }
      if (request.method === 'POST') { bucket.events.push(...JSON.parse(body).map((one) => ({ id: next++, ...one }))); return answer(200, null); }
      const from = Date.parse(url.searchParams.get('start')), to = Date.parse(url.searchParams.get('end'));
      answer(200, bucket.events.filter((one) => Date.parse(one.timestamp) <= to && Date.parse(one.timestamp) + one.duration * 1000 >= from));
    });
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  t.after(() => { server.close(); rmSync(dir, { recursive: true, force: true }); });
  const run = (...args) => new Promise((resolve) => {
    const child = spawn(script, args, { env: { ...process.env, XDG_STATE_HOME: dir, ACTIVITYWATCH_URL: `http://127.0.0.1:${port}` } });
    let out = '';
    child.stdout.on('data', (part) => { out += part; });
    child.on('close', (code) => resolve({ code, out }));
  });
  return { run, buckets, asked, server, keep: (day, entries) => writeFileSync(join(dir, 'dotfiles-shell/days', `${day}.json`), JSON.stringify(entries)) };
}

const watcher = (more) => ({ type: 'afkstatus', hostname: host, events: [], ...more });

test('when somebody was here, and nothing else that ActivityWatch knows', async (t) => {
  const status = (timestamp, duration, status) => ({ timestamp, duration, data: { status } });
  const { run, asked } = await world(t, {
    window: { type: 'currentwindow', hostname: host, events: [{ timestamp: '2026-12-25T10:00:00Z', duration: 5, data: { app: 'secret', title: 'secret' } }] },
    phone: watcher({ hostname: 'phone', events: [status('2026-12-25T10:00:00Z', 60, 'afk')] }),
    here: watcher({ events: [status('2026-12-25T18:41:50.748663650Z', 60.5, 'afk'), status('2026-12-25T10:00:00Z', 1.0004, 'not-afk'), status('2026-12-01T10:00:00Z', 60, 'afk')] }),
  });
  const { code, out } = await run('presence', String(Date.parse('2026-12-25T00:00:00Z')), String(Date.parse('2026-12-26T00:00:00Z')));
  assert.equal(code, 0);
  assert.deepEqual(JSON.parse(out), [
    { since: Date.parse('2026-12-25T10:00:00Z'), until: Date.parse('2026-12-25T10:00:01Z'), here: true },
    { since: Date.parse('2026-12-25T18:41:50.749Z'), until: Date.parse('2026-12-25T18:42:51.249Z'), here: false },
  ]);
  assert.deepEqual(asked, ['GET ', 'GET here/events'], 'no other bucket is read');
});

test('without a watcher or a server it fails, and says nothing', async (t) => {
  const { run, server } = await world(t, { phone: watcher({ hostname: 'phone' }) });
  assert.deepEqual([(await run('presence', '1', '2')).code === 0, (await run('presence', '1', '2')).out], [false, '']);
  assert.deepEqual([(await run('presence', '1', 'x')).code, (await run('publish', '../../x')).code, (await run()).code], [2, 2, 2]);
  server.close();
  assert.notEqual((await run('presence', '1', '2')).code, 0);
  assert.notEqual((await run('publish', '2026-12-26')).code, 0);
});

test('its bucket has what the day has, however often it is told', async (t) => {
  const { run, buckets, keep, asked } = await world(t), id = `aw-watcher-tasks_${host}`;
  const time = (day, hours, minutes = 0, ms = 0) => new Date(2026, 11, day, hours, minutes, 0, ms).getTime(), entry = (name, since, until, more) => ({ name, id: '', since, until, done: false, ...more });
  const there = () => buckets[id].events.map((one) => `${one.data.title} ${Date.parse(one.timestamp)} ${one.duration}`).sort();
  keep('2026-12-25', [entry('late "night"', time(25, 22), time(25, 23))]);
  const day = [entry('over midnight', time(25, 23, 50), time(26, 0, 20, 7)), entry('relax', time(26, 9), time(26, 10)), entry('a slip', time(26, 11), time(26, 11, 0, 500)), entry('gone', time(26, 12), time(26, 13), { void: true })];
  keep('2026-12-26', day);
  assert.equal((await run('publish', '2026-12-24', '2026-12-25', '2026-12-26')).code, 0);
  assert.deepEqual([buckets[id].type, buckets[id].hostname], ['app.task', host]);
  const all = [`late "night" ${time(25, 22)} 3600`, `over midnight ${time(25, 23, 50)} 1800.007`, `relax ${time(26, 9)} 3600`];
  assert.deepEqual(there(), all);
  asked.length = 0;
  assert.equal((await run('publish', '2026-12-25', '2026-12-26')).code, 0);
  assert.deepEqual(there(), all);
  assert.deepEqual(asked.filter((one) => /POST .*events|DELETE/.test(one)), [], 'nothing is written twice');
  // Corrected: another name, another end, taken away. The day before is left alone.
  keep('2026-12-26', [entry('thesis', day[0].since, day[0].until), entry('relax', day[1].since, time(26, 9, 30))]);
  assert.equal((await run('publish', '2026-12-26')).code, 0);
  assert.deepEqual(there(), [all[0], `relax ${time(26, 9)} 1800`, `thesis ${time(25, 23, 50)} 1800.007`]);
  keep('2026-12-26', []);
  assert.equal((await run('publish', '2026-12-26')).code, 0);
  assert.deepEqual(there(), [all[0]]);
  // In the file of a later day it would never be found again, and be added each time.
  keep('2026-12-26', [entry('misplaced', time(24, 9), time(24, 10))]);
  for (let i = 0; i < 2; i++) assert.equal((await run('publish', '2026-12-26')).code, 0);
  assert.deepEqual(there(), [all[0]]);
});
