import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// What a line in the "Now" panel means (quickshell/utils/Compose.js).
const source = readFileSync(new URL('../quickshell/utils/Compose.js', import.meta.url), 'utf8').replace('.pragma library', '');
const { compose, isLater, stamp } = new Function(`${source}; return { compose, isLater, stamp };`)();

const at = new Date(2026, 11, 25, 14, 50).getTime(); // a Friday
const known = { projects: ['Client Work', 'Thesis', 'Home Lab', 'Home Repairs'], running: true };
const free = { ...known, running: false };
const read = (line, about = known) => compose(line, at, about);
function each(cases, about) {
  for (const [line, wanted] of Object.entries(cases)) {
    const found = read(line, about);
    for (const key in wanted) assert.deepEqual(found[key], wanted[key], `"${line}" -> ${key}, all: ${JSON.stringify(found)}`);
  }
}

test('a length is read at the end only', () => each({
  'thesis chapter 2 50m': { title: 'thesis chapter 2', minutes: 50 },
  'proposal 1h30': { title: 'proposal', minutes: 90 },
  'proposal 1.5h': { minutes: 90 },
  'ngoding 2 jam': { title: 'ngoding', minutes: 120 },
  'ngoding 1 jam 30 menit': { title: 'ngoding', minutes: 90 },
  'write for 45 min': { title: 'write', minutes: 45 },
  'nulis selama 1 jam': { title: 'nulis', minutes: 60 },
  'review sampai 16:00': { title: 'review', minutes: 70 },
  'review until 4pm': { minutes: 70 },
  'review sampai jam 4 sore': { title: 'review', minutes: 70 },
  '50m': { title: '', minutes: 50 },
  'thesis chapter 12': { title: 'thesis chapter 12', minutes: 0 },
  'run 10m cable test': { title: 'run 10m cable test', minutes: 0 },
  'review sampai 14:00': { title: 'review sampai', minutes: 0 },
}));

test('days and times, in both languages', () => each({
  'besok kirim proposal': { title: 'kirim proposal', day: 1, due: false },
  'kirim proposal jumat': { title: 'kirim proposal', day: 7 },
  'kirim proposal hari senin': { title: 'kirim proposal', day: 3 },
  'send it next monday': { title: 'send it', day: 3 },
  'send it next saturday': { day: 8 },
  'kirim senin depan': { title: 'kirim', day: 3 },
  'bayar kos minggu depan': { title: 'bayar kos', day: 7 },
  'bayar kos minggu': { title: 'bayar kos', day: 2 },
  'bayar kos lusa': { day: 2 },
  'send it due monday': { title: 'send it', day: 3, due: true },
  'kirim paling lambat rabu': { title: 'kirim', day: 5, due: true },
  'send it by 28 dec': { title: 'send it', day: 3, due: true },
  'laporan 12 jan': { title: 'laporan', day: 18 },
  'laporan 3/1': { day: 9 },
  'laporan 2026-12-28': { day: 3 },
  'laporan 3 hari lagi': { title: 'laporan', day: 3 },
  'laporan akhir bulan': { day: 6 },
  'fix it this weekend': { title: 'fix it', day: 1 },
  'call the bank tomorrow 14:00': { title: 'call the bank', day: 1, time: 840 },
  'telpon bank besok jam 2 siang': { title: 'telpon bank', day: 1, time: 840 },
  'rapat jam 8 malam': { title: 'rapat', day: 0, time: 1200 },
  'standup 09:00': { day: 1, time: 540 },
  'laporan 31 feb': { title: 'laporan 31 feb', day: -1 },
  'makan jumat sama budi': { title: 'makan jumat sama budi', day: -1 },
  'friday report': { title: 'friday report', day: -1 },
  '"meeting jumat" 30m': { title: 'meeting jumat', day: -1, minutes: 30 },
}));

test('what comes back', () => each({
  'proposal 1h 20m': { title: 'proposal', minutes: 80 },
  'proposal 1h 20 pages': { title: 'proposal 1h 20 pages', minutes: 0 },
  'olahraga tiap hari': { title: 'olahraga', every: 'every day', day: 0 },
  'weekly review every monday': { title: 'weekly review', every: 'every week on Monday', said: 'every Monday', day: 3 },
  'bersih-bersih tiap 2 minggu': { title: 'bersih-bersih', every: 'every 2 weeks' },
  'gereja tiap hari minggu': { title: 'gereja', every: 'every week on Sunday', day: 2 },
  'bayar kos tiap bulan': { every: 'every month' },
  'standup setiap hari kerja 10:00': { title: 'standup', every: 'every weekday', time: 600 },
  'every day counts': { title: 'every day counts', every: '' },
}));

test('symbols are those of TaskNotes, anywhere in the line', () => {
  each({
    'kirim invoice +client besok !': { title: 'kirim invoice', projects: ['Client Work'], day: 1, priority: 'high' },
    '+thesis baca bab 3 !!': { title: 'baca bab 3', projects: ['Thesis'], priority: 'highest' },
    'x +[[Client Work]]': { title: 'x', projects: ['Client Work'] },
    'x +client-work': { projects: ['Client Work'] },
    'buy cable #errand @town': { title: 'buy cable', tags: ['errand'], contexts: ['town'] },
    'balas email penting': { title: 'balas email', priority: 'high' },
    'mail a@b.com': { title: 'mail a@b.com', contexts: [] },
    'wow! really': { title: 'wow! really', priority: '' },
  });
  each({ 'x +nothing besok': { title: 'x +nothing', projects: [], day: 1, choices: null } });
});

test('a project that is not clear yet is offered', () => {
  assert.deepEqual(read('x +home').choices, { from: 2, names: ['Home Lab', 'Home Repairs'] });
  assert.deepEqual(read('x +').choices.names, known.projects);
  assert.equal(read('x +home besok').choices, null, 'the line went on');
  assert.deepEqual(read('x +homel').projects, ['Home Lab']);
  assert.equal(read('+', free).choices.names.length, 4);
});

test('when it began', () => each({
  'fix the clock -20m': { title: 'fix the clock', ago: 20 },
  'fix the clock dari 14:20': { title: 'fix the clock', ago: 30 },
  'fix the clock 20m lalu 50m': { title: 'fix the clock', ago: 20, minutes: 50 },
  'fix the clock now': { title: 'fix the clock', fresh: true, ago: 0 },
  'fix the clock dari 15:20': { title: 'fix the clock dari', ago: 0, time: 920 },
}));

test('orders are a line of their own', () => {
  each({
    '+': { kind: 'more', minutes: 10 }, '+25': { kind: 'more', minutes: 25 }, '+ 1h': { kind: 'more', minutes: 60 },
    'tambah 15 menit': { kind: 'more', minutes: 15 }, '5 menit lagi': { kind: 'more', minutes: 5 }, '10 more minutes': { kind: 'task' },
    'break': { kind: 'break', minutes: 0, line: '' }, 'istirahat 15m': { kind: 'break', minutes: 15 },
    'jeda: fix figure 3': { kind: 'break', line: 'fix figure 3' }, 'break 10m: read page 4': { kind: 'break', minutes: 10, line: 'read page 4' },
    'break up the task': { kind: 'task', title: 'break up the task' }, 'stop motion video': { kind: 'task' },
    'lanjut': { kind: 'resume' }, 'beres': { kind: 'done' }, 'ga jadi': { kind: 'drop' }, 'cancel the order': { kind: 'task' },
    'santai': { kind: 'quiet', minutes: 60 }, 'santai 2 jam': { kind: 'quiet', minutes: 120 },
    'ingetin tiap 5m': { kind: 'set', name: 'every', value: 5 }, 'remind off': { kind: 'set', name: 'every', value: 0 }, 'ask after 0': { kind: 'set', name: 'ask', value: 0 }, 'remind every 5': { kind: 'set', name: 'every', value: 5 },
    'tanya setelah 30m': { kind: 'set', name: 'ask', value: 30 }, 'biasanya 45m': { kind: 'set', name: 'limit', value: 45 },
    'time format 1:20': { kind: 'set', name: 'time', value: 'clock' }, 'format waktu 0:42': { kind: 'set', name: 'time', value: 'clock' },
    'time format 1h 20m': { kind: 'set', name: 'time', value: 'words' }, 'format waktu pakai 42m': { kind: 'set', name: 'time', value: 'words' },
    'time format of the api 20m': { kind: 'task', title: 'time format of the api', minutes: 20 },
    'remind mom 5m': { kind: 'task', title: 'remind mom', minutes: 5 },
    '> ide font kitty': { kind: 'park', title: 'ide font kitty' }, 'catat: a, b': { kind: 'park', title: 'a, b' },
  });
  each({ '+10m': { kind: 'task', title: '+10m' } }, free);
});

test('every mark is on its own, and what is not marked is the name', () => {
  for (const line of ['fix the bar clock -10m 45m', 'a besok 14:00 30m !', 'b due monday +client !!  #x', '  besok   kirim  "x 5m"  1h ']) {
    const { marks, title } = read(line);
    marks.sort((a, b) => a[0] - b[0]).forEach(([from, to], i) => {
      assert.ok(to > from && (!i || from >= marks[i - 1][1]), `${line}: ${JSON.stringify(marks)}`);
      assert.equal(line.slice(from, to), line.slice(from, to).trim());
    });
    assert.ok(!/\s{2}/.test(title));
  }
  assert.deepEqual(read('').marks, []);
});

test('later is not now, and the vault gets a date', () => {
  const later = (line) => isLater(read(line), at);
  assert.deepEqual(['x', 'x 50m', 'x today', 'x 16:00', 'x besok', 'x due fri', 'x tiap hari'].map(later), [false, false, false, true, true, true, true]);
  assert.equal(stamp(read('x besok jam 2 siang'), at), '2026-12-26T14:00');
  assert.equal(stamp(read('x 12 jan'), at), '2027-01-12');
  assert.equal(stamp(read('x'), at), '');
});
