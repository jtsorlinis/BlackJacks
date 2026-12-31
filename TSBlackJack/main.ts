const { writeSync } = process.getBuiltinModule("node:fs");

const G = 128, SHOE = 416, READY = 392, D = 8;
const STEP = -1640531527, NEXT = 2079216359;
const KK = new Int32Array([0x21f0aaad, 0x735a2d97, NEXT, STEP]);
const cards = new Uint8Array(65536), view = new DataView(cards.buffer);
const T = new Int32Array(8448), O = new Int32Array(4096), DO = new Int32Array(256), W = new Int32Array(256);
const PAY = new Int32Array(256);
const pos = new Int32Array(G), start = new Int32Array(G), base = new Int32Array(G), ready = new Int32Array(G);
const bet = new Int32Array(G), S = new Int32Array(G * 5), SD = new Int32Array(G), list = new Int32Array(G + 1), seeds = new Int32Array(G + D);
const extras = new Int32Array(G * 15 * 3);
const earnings = new Float64Array(5);
const fresh = new Uint8Array(SHOE * D);
const c0 = cards.subarray(0, 416);
const c1 = cards.subarray(416, 832);
const c2 = cards.subarray(832, 1248);
const c3 = cards.subarray(1248, 1664);
const c4 = cards.subarray(1664, 2080);
const c5 = cards.subarray(2080, 2496);
const c6 = cards.subarray(2496, 2912);
const c7 = cards.subarray(2912, 3328);
let extraCount = 0, replays = 0;

const HL = [1, 1, 1, 1, 1, 0, 0, 0, -1, -1];
const LIVE = 0x800, NT = 0x1000, SPLIT = 496 * 16;
const stand = (t: number) => LIVE | (t < 17 ? 3 : t - 13) << 4;
const dstand = (t: number) => LIVE | (t < 17 ? 9 : t - 7) << 4;
const rowOf = (k: number, t: number, soft: boolean) => (256 + k * 26 + (soft ? 17 + t - 12 : t - 4)) << 4;
function next(k: number, t: number, soft: boolean) {
  if (k === 4) return t > 21 ? 256 : t > 16 ? (t & 7) * 16 + 256 : rowOf(4, t, soft);
  if (k === 5) return t > 21 ? 2 << 4 : dstand(t);
  if (t > 21) return 0;
  if (soft ? t < 18 || t === 18 && k === 3 : t < 12 || t < 17 && (k > 1 || t === 12 && k === 0)) return rowOf(k, t, soft);
  return stand(t);
}
function build() {
  for (let r = 0; r < 256; r++) T.fill(r << 4, r << 4, (r << 4) + 16);
  for (let r = 496; r < 512; r++) T.fill(r << 4, r << 4, (r << 4) + 16);
  for (let k = 0; k < 6; k++) for (let s = 0; s < 2; s++) for (let t = s ? 12 : 4; t < 21; t++) {
    const row = rowOf(k, t, s > 0);
    for (let c = 0; c < 10; c++) {
      let u = t + c + 2, soft = s > 0;
      if (c === 9) if (soft || t >= 11) u -= 10; else soft = true;
      if (u > 21 && soft) { u -= 10; soft = false; }
      T[row + c] = -HL[c] << 16 | next(k, u, soft) | 1;
    }
  }
  const CLASS = [0, 0, 1, 1, 1, 2, 2, 3, 3, 3];
  for (let x = 0; x < 11; x++) for (let a = 0; a < 10; a++) for (let b = 0; b < 10; b++) {
    let t = a + b + 4, soft = a === 9 || b === 9;
    if (a + b === 18 && soft) t = 12;
    const v = x + 2;
    let e = next(CLASS[x], t, soft);
    const plain = !(a === b && a !== 3 && a !== 8);
    if (x === 10) e = stand(t);
    else {
      if (t === 21) e = 1 << 4;
      else if (soft ? t > 12 && t < 19 && v < 7 && v > (t < 15 ? 4 : t < 17 ? 3 : 2) : t === 9 ? v > 2 && v < 7 : t === 10 ? v < 10 : t === 11 && v < 11) e = rowOf(5, t, soft);
      if (!plain) {
        W[x << 4 | a] = e;
        const p = a + 2;
        if (p === 11 || p === 8 || (p === 9 ? v !== 7 && v < 10 : p === 6 ? v < 7 : p === 4 ? v === 5 || v === 6 : v < 8)) e = SPLIT + (a << 4);
      }
    }
    O[x << 8 | b << 4 | a] = e + (HL[a] + HL[b] << 16);
  }
  for (let a = 0; a < 10; a++) for (let b = 0; b < 10; b++) {
    let t = a + b + 4;
    const soft = a === 9 || b === 9;
    if (t === 22) t = 12;
    DO[b << 4 | a] = next(4, t, soft) + (HL[a] + HL[b] << 16) + (t === 21 ? 10 : a);
  }
  for (let d = 0; d < 6; d++) for (let i = 0; i < 15; i++) {
    const dt = d ? d + 16 : 0, dbl = i > 8 || i === 2, t = i < 3 ? 0 : i < 9 ? i + 13 : i + 7;
    PAY[i << 4 | d] = i === 1 ? 3 : i === 0 ? -2 : i === 2 ? -4 : Math.sign(t - dt) * (dbl ? 4 : 2);
  }
  for (let i = 0; i < SHOE * D; i++) {
    const r = i % SHOE % 13;
    fresh[i] = r === 0 ? 9 : r > 9 ? 8 : r - 1;
  }
}

function shuffle(at: number, seed: number) {
  const _KK = KK, _c0 = c0, _c1 = c1, _c2 = c2, _c3 = c3, _c4 = c4, _c5 = c5, _c6 = c6, _c7 = c7, _cards = cards;
  const A = _KK[0], B = _KK[1], K = _KK[2], Q = _KK[3];
  _cards.set(fresh, 0);
  let n = 416 / 4294967296, t = 0, x = 0, j0 = 0, j1 = 0, j2 = 0, j3 = 0, j4 = 0, j5 = 0, j6 = 0, j7 = 0;
  for (let i = 415; i >= SHOE - READY; i--) {
    seed = seed + Q | 0;
    let s = seed;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j0 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j1 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j2 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j3 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j4 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j5 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j6 = ((t ^ t >>> 15) >>> 0) * n | 0;
    s = s + K | 0;
    t = Math.imul(s ^ s >>> 16, A); t = Math.imul(t ^ t >>> 15, B); j7 = ((t ^ t >>> 15) >>> 0) * n | 0;
    x = _c0[i]; _c0[i] = _c0[j0]; _c0[j0] = x;
    x = _c1[i]; _c1[i] = _c1[j1]; _c1[j1] = x;
    x = _c2[i]; _c2[i] = _c2[j2]; _c2[j2] = x;
    x = _c3[i]; _c3[i] = _c3[j3]; _c3[j3] = x;
    x = _c4[i]; _c4[i] = _c4[j4]; _c4[j4] = x;
    x = _c5[i]; _c5[i] = _c5[j5]; _c5[j5] = x;
    x = _c6[i]; _c6[i] = _c6[j6]; _c6[j6] = x;
    x = _c7[i]; _c7[i] = _c7[j7]; _c7[j7] = x;
    n -= 1 / 4294967296;
  }
  _cards.copyWithin(at, 0, SHOE * D);
}
function reshuffle(at: number, seed: number) {
  for (let i = 0; i < SHOE; i++) cards[at + i] = fresh[i];
  for (let i = SHOE - 1; i > 0; i--) {
    seed = seed + STEP | 0;
    let t = Math.imul(seed ^ seed >>> 16, 0x21f0aaad); t = Math.imul(t ^ t >>> 15, 0x735a2d97);
    const j = at + (((t ^ t >>> 15) >>> 0) * (i + 1) / 4294967296 | 0), x = cards[at + i];
    cards[at + i] = cards[j]; cards[j] = x;
  }
}

function split(k: number, g: number) {
  const _O = O, _S = S, _T = T, _W = W, _cards = cards, _extras = extras, _pos = pos, _start = start;
  const at = k * G + g, a = _S[at] >> 4 & 15, x = _cards[(_start[g] & 65535) - 5];
  let P = _pos[g], hands = 2, done = 0, first = 0, live = 0;
  while (done < hands) {
    const c = _cards[P & 65535];
    P += (HL[c] << 16) - 1;
    let e;
    if (a === 9) e = stand(c === 9 ? 12 : c + 13);
    else {
      e = _O[x << 8 | c << 4 | a] & 8191;
      if (e >= SPLIT) {
        if (hands < 4) { hands++; continue; }
        e = _W[x << 4 | a];
      }
      while (e & NT) { e = _T[(e & 8176) + _cards[P & 65535]]; P -= e & 0xffff0001; }
    }
    live |= e & LIVE;
    if (done === 0) first = e;
    else {
      _extras[extraCount] = g; _extras[extraCount + 1] = k; _extras[extraCount + 2] = e; extraCount += 3;
    }
    done++;
  }
  _pos[g] = P;
  _S[at] = first | live;
}

function deal(n: number) {
  const _DO = DO, _O = O, _S = S, _SD = SD, _base = base, _bet = bet, _cards = cards, _pos = pos, _start = start, _view = view;
  for (let g = 0; g < n; g = g + 1 | 0) {
    const P = _pos[g], u = P & 65535;
    const tc = (Math.imul(P >> 16, 52) / ((u - _base[g] | 0) + 1 | 0) | 0) - 2 | 0;
    _bet[g] = 1 + (tc & ~(tc >> 31)) | 0;
    _start[g] = P;
    const w = _view.getInt32(u - 3 | 0, true) | _view.getInt32(u - 9 | 0, true) << 4;
    const de = _DO[_cards[u - 5 | 0] | _cards[u - 11 | 0] << 4], x = (de & 15) << 8;
    const a = _O[x + (w >>> 24) | 0], b = _O[x + (w >>> 16 & 255) | 0], c = _O[x + (w >>> 8 & 255) | 0], d = _O[x + (w & 255) | 0];
    const e = _O[x + (_cards[u - 4 | 0] | _cards[u - 10 | 0] << 4) | 0];
    _S[g] = a; _S[G + g | 0] = b; _S[2 * G + g | 0] = c; _S[3 * G + g | 0] = d; _S[4 * G + g | 0] = e; _SD[g] = de;
    _pos[g] = P - 12 + ((((((a + b | 0) + c | 0) + d | 0) + e | 0) + de | 0) & 0xffff0000) | 0;
  }
}
function play(o: number, n: number, k: number) {
  const _S = S, _T = T, _cards = cards, _list = list, _pos = pos;
  let l = 0;
  for (let g = 0; g < n; g = g + 1 | 0) {
    const P = _pos[g], i = o + g | 0, e = _T[(_S[i] & 8176) + _cards[P & 65535] | 0];
    _S[i] = e;
    _pos[g] = P - (e & 0xffff0001) | 0;
    _list[l] = g;
    l = l + (e >>> 12 & 1) | 0;
  }
  while (l > 0) {
    const m = l;
    l = 0;
    for (let i = 0; i < m; i = i + 1 | 0) {
      const g = _list[i], s = _S[o + g | 0] & 8176;
      if (s >= SPLIT) split(k, g);
      else {
        const P = _pos[g], e = _T[s + _cards[P & 65535] | 0];
        _S[o + g | 0] = e;
        _pos[g] = P - (e & 0xffff0001) | 0;
        _list[l] = g;
        l = l + (e >>> 12 & 1) | 0;
      }
    }
  }
}
function dealer(n: number) {
  const _S = S, _SD = SD, _T = T, _cards = cards, _list = list, _pos = pos;
  let l = 0;
  for (let g = 0; g < n; g = g + 1 | 0) {
    const live = _S[g] | _S[G + g | 0] | _S[2 * G + g | 0] | _S[3 * G + g | 0] | _S[4 * G + g | 0];
    const P = _pos[g], e = _T[(_SD[g] & 8176 & -(live >>> 11 & 1)) + _cards[P & 65535] | 0];
    _SD[g] = e;
    _pos[g] = P - (e & 0xffff0001) | 0;
    _list[l] = g;
    l = l + (e >>> 12 & 1) | 0;
  }
  while (l > 0) {
    const m = l;
    l = 0;
    for (let i = 0; i < m; i = i + 1 | 0) {
      const g = _list[i], P = _pos[g], e = _T[(_SD[g] & 8176) + _cards[P & 65535] | 0];
      _SD[g] = e;
      _pos[g] = P - (e & 0xffff0001) | 0;
      _list[l] = g;
      l = l + (e >>> 12 & 1) | 0;
    }
  }
}
function settleExtras() {
  const _PAY = PAY, _SD = SD, _bet = bet, _earnings = earnings, _extras = extras, _pos = pos, _ready = ready;
  for (let i = 0; i < extraCount; i += 3) {
    const g = _extras[i];
    if ((_pos[g] & 65535) >= _ready[g]) _earnings[_extras[i + 1]] += _PAY[(_extras[i + 2] & 240) + (_SD[g] >>> 4 & 7)] * _bet[g] * 5;
  }
  extraCount = 0;
}
function settle(n: number) {
  const _PAY = PAY, _S = S, _SD = SD, _base = base, _bet = bet, _earnings = earnings, _pos = pos;
  let p = 0, q = 0, r = 0;
  for (let g = n - 1 | 0; g >= 0; g = g - 1 | 0) {
    const d = _SD[g] >>> 4 & 7, m = _bet[g], u = _pos[g] & 65535;
    p = p + Math.imul(_PAY[(_S[g] & 240) + d | 0] + (_PAY[(_S[G + g | 0] & 240) + d | 0] << 16) | 0, m) | 0;
    q = q + Math.imul(_PAY[(_S[2 * G + g | 0] & 240) + d | 0] + (_PAY[(_S[3 * G + g | 0] & 240) + d | 0] << 16) | 0, m) | 0;
    r = r + Math.imul(_PAY[(_S[4 * G + g | 0] & 240) + d | 0], m) | 0;
    if (u < _base[g] + 51) n = close(g, n, d, m, u);
  }
  _earnings[0] += (p << 16 >> 16) * 5; _earnings[1] += (p - (p << 16 >> 16) >> 16) * 5;
  _earnings[2] += (q << 16 >> 16) * 5; _earnings[3] += (q - (q << 16 >> 16) >> 16) * 5;
  _earnings[4] += r * 5;
  return n;
}
function close(g: number, n: number, d: number, m: number, u: number) {
  if (u < ready[g]) {
    if (u < base[g] - 1) throw new Error("Shoe exhausted");
    for (let k = 0; k < 5; k++) earnings[k] -= PAY[(S[k * G + g] & 240) + d] * m * 5;
    reshuffle(base[g], seeds[base[g] / SHOE - D]);
    ready[g] = base[g] - 1;
    pos[g] = start[g];
    replays++;
    return n;
  }
  n--;
  pos[g] = pos[n]; base[g] = base[n]; ready[g] = ready[n];
  return n;
}

function simulate(rounds: number, seed: number) {
  const _base = base, _pos = pos, _ready = ready, _seeds = seeds;
  build();
  const interval = rounds > 1000 ? Math.floor(rounds / 100) : 0;
  let played = 0, nextProgress = interval, batch = 0;
  while (played < rounds) {
    let n = Math.max(1, Math.min(batch < 8 ? 8 : batch < 16 ? 32 : G, Math.floor((rounds - played) / 31)));
    for (let i = 0; i < n; i += D) {
      shuffle((i + D) * SHOE, seed + Math.imul(NEXT, i) | 0);
      for (let d = 0; d < D; d++) _seeds[i + d] = seed + Math.imul(NEXT, i + d) | 0;
    }
    seed = seed + Math.imul(NEXT, n) | 0;
    for (let i = 0; i < n; i++) { _base[i] = (i + D) * SHOE; _pos[i] = _base[i] + SHOE - 1; _ready[i] = _base[i] + (played === 0 ? 50 : SHOE - READY - 1); }
    while (n > 0 && played < rounds) {
      const before = n;
      replays = 0;
      deal(n);
      for (let k = 0; k < 5; k++) play(k * G, n, k);
      dealer(n);
      if (extraCount > 0) settleExtras();
      n = settle(n);
      played += before - replays;
    }
    batch++;
    if (interval && nextProgress <= played) {
      let text = "";
      do {
        text += `\tProgress: ${Math.floor(nextProgress * 100 / rounds)}%\r`;
        nextProgress += interval;
      } while (nextProgress <= played);
      writeSync(2, text);
    }
  }
}

const formatReturnHalfEven = (value: number): string => {
  const fixed = value.toFixed(2);
  const lastDigit = Number(fixed.at(-1));
  const isHalfway = Number.isInteger(value * 8) && (value * 8) % 2 !== 0;
  return isHalfway && lastDigit % 2 === 1 ? fixed.slice(0, -1) + (lastDigit - 1) : fixed;
};
const args = process.argv.slice(2);
const rounds = Number(args[0] ?? 1000000);
if (args.length > 2 || args.some(arg => !/^[0-9]+$/.test(arg)) || rounds < 1 || rounds > 0x7fffffff
    || (args.length === 2 && Number(args[1]) > 0xffffffff)) {
  console.error("Usage: main.ts [rounds [seed]]");
  process.exit(1);
}
const seed = args.length === 2 ? Number(args[1]) : Date.now();
const from = performance.now();
simulate(rounds, seed | 0);
const seconds = (performance.now() - from) / 1000;
let casino = 0, text = "";
earnings.forEach((amount, i) => {
  casino -= amount;
  text += `Player ${i + 1} earnings: ${amount}\t\tReturn: ${formatReturnHalfEven(amount / (rounds * 10) * 100)}%\n`;
});
writeSync(1, `${text}Casino earnings: ${casino}\nPlayed ${rounds} rounds in ${seconds.toFixed(3)} seconds\n`);
