'use strict';
// Unconditional: the first shore.
// A small light finds a hollow suit of armor on a night beach and learns to walk in it.
// Pixel art is drawn into a 200x112 canvas and scaled up; words are drawn at full resolution on top.

// ---------------------------------------------------------------- constants

const W = 200, H = 112;
const HORIZON = 62;
const GROUND = 92;           // y of the sand's surface
const LEVEL_END = 2640;      // world width
const END_X = 2540;          // where the walk ends
const BREATH = 10;           // one breath, as in the app: 4 seconds in, 6 out
const INHALE = 4;
const SAVE_KEY = 'unconditional-first-shore-v1';

// Colors from the app: the Midnight orb, the sand of "one step at a time", Tide water, and Ember warmth.
const C = {
  orbGlow: '#4f7be0', orbBody: '#141b3a', orbLight: '#9cc2ff',
  ember: '#f6c38b', emberDeep: '#e9785e', pearl: '#fff6e8',
  sandNight: '#3b342b', sandNightDeep: '#2e2822', sandDay: '#f4ebdd', sandDayDeep: '#eadbc4',
  printNight: '#786a55', printDay: '#c2a982', wet: '#a8906d', wetNight: '#1e1a15',
  ink: '#4a3b2a',
  sea: '#2e7d8c', seaLight: '#7fd1c7', foam: '#d6f5ef',
  dusk: '#8a6fb0', duskLight: '#b9a2db',
};

// ---------------------------------------------------------------- helpers

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const ease = t => t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
function hex(c) { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; }
function mix(a, b, t) {
  const x = hex(a), y = hex(b);
  return 'rgb(' + Math.round(lerp(x[0], y[0], t)) + ',' + Math.round(lerp(x[1], y[1], t)) + ',' + Math.round(lerp(x[2], y[2], t)) + ')';
}
function gradient(stops, t) {
  // stops: [[t, color], ...] sorted
  for (let i = 0; i < stops.length - 1; i++) {
    if (t <= stops[i + 1][0]) {
      const k = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0]);
      return mix(stops[i][1], stops[i + 1][1], clamp(k, 0, 1));
    }
  }
  return stops[stops.length - 1][1];
}
function hash(n) { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); }
const overlap = (a, b) => a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;

// ---------------------------------------------------------------- canvas

const view = document.getElementById('view');
const vctx = view.getContext('2d');
const low = document.createElement('canvas');
low.width = W; low.height = H;
const g = low.getContext('2d');
let scale = 1, k = 1; // css scale, and device pixels per game pixel

function resize() {
  const dpr = window.devicePixelRatio || 1;
  const portraitTouch = matchMedia('(orientation: portrait) and (pointer: coarse)').matches;
  const availW = window.innerWidth;
  const availH = portraitTouch ? window.innerHeight * 0.55 : window.innerHeight;
  scale = Math.min(availW / W, availH / H);
  if (scale > 2) scale = Math.floor(scale * 2) / 2; // keep pixels even when there's room
  view.style.width = Math.floor(W * scale) + 'px';
  view.style.height = Math.floor(H * scale) + 'px';
  view.width = Math.floor(W * scale * dpr);
  view.height = Math.floor(H * scale * dpr);
  k = view.width / W;
}
window.addEventListener('resize', resize);
resize();

function px(x, y, color, w = 1, h = 1) { g.fillStyle = color; g.fillRect(Math.round(x), Math.round(y), w, h); }

// Sprites are rows of characters; each character names a color in the palette passed in.
function sprite(rows, pal, x, y, flip = false, alpha = 1) {
  g.globalAlpha = alpha;
  const w = rows[0].length;
  for (let r = 0; r < rows.length; r++) {
    const row = rows[r];
    for (let c = 0; c < w; c++) {
      const ch = row[c];
      if (ch === '.' || !pal[ch]) continue;
      g.fillStyle = pal[ch];
      g.fillRect(Math.round(x) + (flip ? w - 1 - c : c), Math.round(y) + r, 1, 1);
    }
  }
  g.globalAlpha = 1;
}

// ---------------------------------------------------------------- sprites

// The armor, facing right. 12 wide, 16 tall. 'o' is the orb showing through the visor.
const ARMOR_TOP = [
  '...aaaaa....',
  '..acccbba...',
  '..abbbbba...',
  '..avvvoOa...',
  '..abbbbba...',
  '...adda.....',
  '.aabbbbbaa..',
  'abcbbbbbcba.',
  'abd.bccb.da.',
  'aba.bbbb.ab.',
  'aa..bbbb..a.',
];
const ARMOR_LEGS = [
  [ // standing
    '...adbbda...',
    '...ab..ba...',
    '...ab..ba...',
    '...ab..ba...',
    '..aaa..aaa..',
  ],
  [ // stride
    '...adbbda...',
    '..ab....ba..',
    '..ab....ba..',
    '.ab......ba.',
    '.aaa....aaa.',
  ],
  [ // passing
    '...adbbda...',
    '....abba....',
    '....abba....',
    '....abba....',
    '...aaaaa....',
  ],
];
const ARMOR = ARMOR_LEGS.map(l => ARMOR_TOP.concat(l));
const ARMOR_KNEEL = ARMOR_TOP.concat(['..aaabbaaa..']);
const armorPal = (glow) => ({ a: '#262a36', b: '#6e7486', c: '#b8becc', d: '#4a4f5e', v: '#0b0f22', o: glow, O: C.orbGlow });

// A small scallop shell for the sand.
const SHELL = ['.ccc.', 'cdcdc', 'cdcdc', '.ccc.'];

// A tally mark the Ledger throws: four strokes and a slash.
const TALLY = ['t.t.t.t', 't.tst.t', 't.s.t.t', 'tst.t.t', 's.t.t.t'];

// ---------------------------------------------------------------- level

const rocks = [
  [430, 26, 10], [470, 20, 18],
  [820, 30, 14], [930, 24, 18], [1040, 30, 14],
  [1500, 28, 12], [1640, 22, 16],
  [1950, 26, 14], [2070, 30, 18], [2190, 24, 14],
].map(([x, w, h]) => ({ x, w, h, y: GROUND - h }));

const tides = [
  { x0: 760, x1: 1120, period: 7, phase: 0 },
  { x0: 1900, x1: 2260, period: 6.5, phase: 2 },
];

const restpoints = [{ x: 1250 }, { x: 2350 }];
const spawnPoints = [150, 1250, 2350];

const ECHO_WORDS = [
  ['fraud', 'still learning'],
  ['too late', 'not over'],
  ['behind', 'on your own path'],
  ["it'll all fall apart again", "you've rebuilt before"],
  ['not enough', 'enough for today'],
];
const echoStarts = [600, 1390, 1470, 1730, 1810];

const decorations = [];
for (let i = 0; i < 70; i++) {
  const x = 40 + i * 37 + hash(i) * 20;
  decorations.push({ x, kind: hash(i + 9) < 0.55 ? 'shell' : (hash(i + 3) < 0.6 ? 'weed' : 'wood'), seed: hash(i + 1) });
}
const stars = [];
for (let i = 0; i < 60; i++) stars.push({ x: hash(i * 3) * 340, y: hash(i * 7 + 1) * (HORIZON - 6), tw: hash(i + 50) * 6 });

// ---------------------------------------------------------------- state

let state = 'menu';    // menu | play | breath | rest | end
let time = 0;
let camX = 0;
let usedTouch = false;
const flags = {};
let player, echoes, ledger, tallies, particles, words, prints, save, intro, breath, restT, endT, shineFx;

function freshSave() { return { cp: 0, ease: 0, possessed: false, echoes: [], ledger: false, rests: [], prints: [] }; }
function loadSave() { try { return JSON.parse(localStorage.getItem(SAVE_KEY)) || null; } catch (e) { return null; } }
function writeSave() {
  save.prints = prints.slice(-700).map(p => Math.round(p.x) * 2 + (p.left ? 1 : 0));
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch (e) { /* private mode: play on without saving */ }
}

function startGame(fromSave) {
  save = fromSave ? (loadSave() || freshSave()) : freshSave();
  prints = (save.prints || []).map(n => ({ x: Math.floor(n / 2), left: n % 2 === 1, wet: 0 }));
  player = {
    x: save.possessed ? spawnPoints[save.cp] : 30, y: GROUND - 15, w: 8, h: 15,
    vx: 0, vy: 0, face: 1, ground: true, light: 5, max: 5, inv: 0, shineCd: 0,
    walk: 0, stepDist: 0, nextLeft: false, wetWas: false,
  };
  intro = save.possessed ? null : { phase: 'float', t: 0, orbX: 30, orbY: GROUND - 20 };
  echoes = echoStarts.map((x, i) => ({
    id: i, x, homeX: x, y: GROUND - 18, w: 10, h: 16, hp: 2, gone: save.echoes.includes(i), fade: 0,
    hurt: 0, speak: 0, words: ECHO_WORDS[i], vx: 0,
  }));
  ledger = { x: 2120, homeX: 2120, y: GROUND - 50, w: 18, h: 13, hp: 5, gone: save.ledger, fade: 0, hurt: 0, throwT: 2, owed: 1204 };
  tallies = []; particles = []; words = []; shineFx = [];
  captions.length = 0; caption = null;
  for (const key in flags) delete flags[key];
  state = 'play';
  document.getElementById('menu').hidden = true;
  document.getElementById('ending').hidden = true;
  document.body.classList.remove('menu');
  camX = clamp(player.x - W * 0.4, 0, LEVEL_END - W);
  if (intro) say('A small light, on a cold shore.', 3.5);
  else say('You come back to the warm stones. Your footprints are still here.', 4);
}

// ---------------------------------------------------------------- captions

const captions = [];
let caption = null;
function say(text, dur = 3.8) { captions.push({ text, dur, t: 0, born: time }); }
function once(key, text, dur) { if (!flags[key]) { flags[key] = true; say(text, dur); } }
function controlsHint() {
  return usedTouch
    ? 'Walk with ◀ ▶. Jump with ▲. Let your light out with ✦.'
    : 'Walk with ← →. Jump with ↑ or Z. Let your light out with X.';
}

// ---------------------------------------------------------------- input

const keys = { left: false, right: false, jump: false, shine: false };
const pressed = { jump: false, shine: false, any: false };
const keyMap = {
  ArrowLeft: 'left', KeyA: 'left', ArrowRight: 'right', KeyD: 'right',
  ArrowUp: 'jump', KeyW: 'jump', KeyZ: 'jump', Space: 'jump',
  KeyX: 'shine', KeyJ: 'shine', KeyK: 'shine', Enter: 'shine',
};
window.addEventListener('keydown', e => {
  const a = keyMap[e.code];
  if (e.code === 'Escape' && state === 'breath') { endBreath(true); return; }
  if (!a) return;
  e.preventDefault();
  if (!keys[a] && (a === 'jump' || a === 'shine')) pressed[a] = true;
  if (!e.repeat) pressed.any = true;
  keys[a] = true;
  unlockAudio();
});
window.addEventListener('keyup', e => { const a = keyMap[e.code]; if (a) keys[a] = false; });

// Touch pads: each finger is checked against the pad under it, so you can slide from ◀ to ▶.
const pads = Array.from(document.querySelectorAll('.pad'));
function readTouches(e) {
  const down = new Set();
  for (const t of e.touches) {
    const el = document.elementFromPoint(t.clientX, t.clientY);
    const pad = el && el.closest && el.closest('.pad');
    if (pad) down.add(pad.dataset.key);
  }
  for (const p of pads) {
    const a = p.dataset.key, on = down.has(a);
    if (on && !keys[a] && (a === 'jump' || a === 'shine')) pressed[a] = true;
    keys[a] = on;
    p.classList.toggle('down', on);
  }
}
const controlsEl = document.getElementById('controls');
['touchstart', 'touchmove', 'touchend', 'touchcancel'].forEach(type =>
  controlsEl.addEventListener(type, e => { e.preventDefault(); readTouches(e); }, { passive: false }));

window.addEventListener('touchstart', e => {
  if (!usedTouch) { usedTouch = true; document.body.classList.add('touch'); setTimeout(resize, 0); }
  pressed.any = true;
  unlockAudio();
  // "skip" in the corner of the breathing ring
  if (state === 'breath') {
    const t = e.touches[e.touches.length - 1];
    const r = view.getBoundingClientRect();
    if (t.clientX > r.right - r.width * 0.22 && t.clientY < r.top + r.height * 0.2) endBreath(true);
  }
}, { passive: true });
window.addEventListener('mousedown', e => {
  pressed.any = true; unlockAudio();
  if (state === 'breath') {
    const r = view.getBoundingClientRect();
    if (e.clientX > r.right - r.width * 0.22 && e.clientY < r.top + r.height * 0.2) endBreath(true);
  }
});

// ---------------------------------------------------------------- sound (soft, optional)

let audio = null;
function unlockAudio() {
  if (audio) return;
  try { audio = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) { audio = false; }
}
function tone(freq, dur = 0.4, vol = 0.05, type = 'sine', slide = 0) {
  if (!audio) return;
  const o = audio.createOscillator(), gn = audio.createGain(), t0 = audio.currentTime;
  o.type = type; o.frequency.setValueAtTime(freq, t0);
  if (slide) o.frequency.linearRampToValueAtTime(freq + slide, t0 + dur);
  gn.gain.setValueAtTime(0, t0);
  gn.gain.linearRampToValueAtTime(vol, t0 + 0.03);
  gn.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  o.connect(gn); gn.connect(audio.destination);
  o.start(t0); o.stop(t0 + dur + 0.05);
}
const buzz = ms => { if (navigator.vibrate) navigator.vibrate(ms); };

// ---------------------------------------------------------------- world queries

function tideLevel(z, t) {
  const s = Math.sin((2 * Math.PI * t) / z.period + z.phase);
  return Math.pow(Math.max(0, (s - 0.15) / 0.85), 1.2) * 10;
}
function waterAt(x) {
  for (const z of tides) if (x > z.x0 && x < z.x1) {
    // the wash thins out toward the ends of the zone
    const edge = Math.min(x - z.x0, z.x1 - x);
    return tideLevel(z, time) * clamp(edge / 30, 0, 1);
  }
  return 0;
}
// How far the night has turned into morning, 0 to 1, from where you are on the shore.
function dawn() { return clamp((camX + W / 2 - 250) / (END_X - 380), 0, 1); }

// ---------------------------------------------------------------- update

function update(dt) {
  time += dt;
  updateCaptions(dt);
  updateParticles(dt);
  if (state === 'play') updatePlay(dt);
  else if (state === 'breath') updateBreath(dt);
  else if (state === 'rest') updateRest(dt);
  else if (state === 'end') updateEnd(dt);
  else if (state === 'menu') { camX = 40 + Math.sin(time * 0.05) * 30; }
  pressed.jump = pressed.shine = pressed.any = false;
}

function updateCaptions(dt) {
  if (state === 'breath') return; // the ring has the screen to itself
  // a line that waited too long is out of date by now, so it's dropped
  while (!caption && captions.length) { const c = captions.shift(); if (time - c.born < 7 || c.keep) caption = c; }
  if (caption) { caption.t += dt; if (caption.t > caption.dur) caption = null; }
}

function updatePlay(dt) {
  if (intro) { updateIntro(dt); return; }
  const p = player;
  const lighter = save.ease * 0.12; // each rest, the armor is a little easier to move in
  const inWater = waterAt(p.x + p.w / 2) > 2 && p.y + p.h > GROUND - waterAt(p.x + p.w / 2);
  const maxSpeed = (46 + lighter * 46) * (inWater ? 0.45 : 1);
  const accel = 200 + lighter * 120;
  const dir = (keys.right ? 1 : 0) - (keys.left ? 1 : 0);

  if (dir) { p.vx += dir * accel * dt; p.face = dir; }
  else { const f = 380 * dt; p.vx = Math.abs(p.vx) <= f ? 0 : p.vx - Math.sign(p.vx) * f; }
  p.vx = clamp(p.vx, -maxSpeed, maxSpeed);
  if (inWater) p.x -= 16 * dt; // the tide pulls you back

  if (pressed.jump && p.ground) { p.vy = -(165 + lighter * 25); p.ground = false; tone(220, 0.15, 0.03, 'triangle', 60); }
  p.vy += 480 * dt;
  moveBody(p, dt);

  // footprints, only on open sand
  if (p.ground && !p.onRock && Math.abs(p.vx) > 1) {
    p.stepDist += Math.abs(p.vx) * dt;
    p.walk += Math.abs(p.vx) * dt;
    if (p.stepDist > 9) {
      p.stepDist = 0;
      prints.push({ x: p.x + p.w / 2 + (p.nextLeft ? -1 : 1), left: p.nextLeft, wet: 0 });
      p.nextLeft = !p.nextLeft;
      if (prints.length > 900) prints.shift();
    }
  } else if (!p.ground) p.walk = 0;

  // the tide washes over prints; they darken, then dry, and stay
  for (const pr of prints) {
    const lv = waterAt(pr.x);
    if (lv > 0.5) pr.wet = 1; else if (pr.wet > 0) pr.wet = Math.max(0, pr.wet - dt * 0.12);
  }
  if (inWater) {
    once('tide', 'The tide comes in. It pulls you backward.', 3.6);
    p.wetWas = true;
  } else if (p.wetWas && waterAt(p.x) < 0.5) {
    p.wetWas = false;
    once('tide2', "Look behind you. The footprints are still there. The tide can't take steps you already took.", 5.5);
  }

  p.inv = Math.max(0, p.inv - dt);
  p.shineCd = Math.max(0, p.shineCd - dt);
  if (pressed.shine && p.shineCd === 0) shine();

  updateEchoes(dt);
  updateLedger(dt);
  updateTallies(dt);

  // restpoints
  for (let i = 0; i < restpoints.length; i++) {
    const r = restpoints[i];
    if (Math.abs(p.x + p.w / 2 - r.x) < 10 && p.ground) {
      if (!save.rests.includes(i)) { startBreath(i); return; }
      flags.nearRest = i;
    }
  }

  // story beats along the way
  if (p.x > 260) once('walk', 'It is heavy. That is all right. Nobody walks well in it at first.', 4);
  if (p.x > 520) once('echoSee', 'Something ahead is talking. It sounds a little like you.', 4);

  if (p.x > END_X) { state = 'end'; endT = 0; p.vx = 0; }

  camX = lerp(camX, clamp(p.x - W * 0.4, 0, LEVEL_END - W), Math.min(1, dt * 6));
}

function updateIntro(dt) {
  const it = intro;
  it.t += dt;
  const armorX = 150;
  if (it.phase === 'float') {
    const dir = (keys.right ? 1 : 0) - (keys.left ? 1 : 0);
    it.orbX = clamp(it.orbX + dir * 32 * dt, 4, 220);
    it.orbY = GROUND - 22 + Math.sin(time * 2) * 2;
    if (it.t > 3.5) once('move', usedTouch ? 'Drift with ◀ ▶.' : 'Drift with ← →.', 3);
    if (it.orbX > 75) once('armor', 'Someone left armor here. It is hollow, and very heavy.', 4);
    if (Math.abs(it.orbX - armorX) < 6) { it.phase = 'enter'; it.t = 0; tone(330, 1.2, 0.05, 'sine', -110); buzz(30); }
    camX = clamp(it.orbX - W * 0.4, 0, LEVEL_END - W);
  } else if (it.phase === 'enter') {
    it.orbX = lerp(it.orbX, armorX, dt * 4);
    it.orbY = lerp(it.orbY, GROUND - 6, dt * 3);
    if (it.t > 0.8) { it.phase = 'rise'; it.t = 0; }
  } else if (it.phase === 'rise') {
    if (it.t > 1.4) {
      intro = null;
      save.possessed = true;
      player.x = armorX - 4; player.y = GROUND - 15;
      writeSave();
      captions.length = 0; caption = null;
      say("It isn't you. It's something to stand up in, for now.", 4);
      say(controlsHint(), 5);
    }
  }
}

function moveBody(b, dt) {
  b.x += b.vx * dt;
  for (const r of rocks) if (overlap(b, r)) {
    if (b.vx > 0 || b.x < r.x) b.x = r.x - b.w; else b.x = r.x + r.w;
    b.vx = 0;
  }
  b.x = clamp(b.x, 0, LEVEL_END - b.w);
  b.y += b.vy * dt;
  b.ground = false; b.onRock = false;
  for (const r of rocks) if (overlap(b, r)) {
    if (b.vy > 0) { b.y = r.y - b.h; b.ground = true; b.onRock = true; }
    else b.y = r.y + r.h;
    b.vy = 0;
  }
  if (b.y + b.h >= GROUND) { b.y = GROUND - b.h; b.vy = 0; b.ground = true; }
}

function visor() { return { x: player.x + player.w / 2 + player.face * 2, y: player.y + 3 }; }

function shine() {
  const p = player, v = visor();
  p.shineCd = 0.55;
  shineFx.push({ x: v.x, y: v.y, t: 0 });
  tone(660, 0.5, 0.04, 'sine', 220);
  const R = 28;
  const hit = (e) => Math.hypot(e.x + e.w / 2 - v.x, e.y + e.h / 2 - v.y) < R + 4;
  for (const e of echoes) if (!e.gone && e.fade === 0 && hit(e)) {
    e.hp--; e.hurt = 0.3; e.vx = Math.sign(e.x - p.x || 1) * 70;
    if (e.hp <= 0) clearEcho(e);
  }
  const L = ledger;
  if (!L.gone && L.fade === 0 && hit(L)) {
    L.hp--; L.hurt = 0.3; L.owed = Math.floor(L.owed * 0.55);
    if (L.hp <= 0) clearLedger();
  }
  for (const t of tallies) if (!t.dead && Math.hypot(t.x - v.x, t.y - v.y) < R) {
    t.dead = true;
    burst(t.x, t.y, 6, C.ember);
  }
}

function clearEcho(e) {
  e.fade = 0.001;
  save.echoes.push(e.id); writeSave();
  words.push({ text: e.words[1], x: e.x + 5, y: e.y - 4, t: 0, warm: true });
  burst(e.x + 5, e.y + 8, 14, C.duskLight);
  tone(523, 0.8, 0.05); tone(784, 1.2, 0.03);
  if (!flags.firstEcho) {
    flags.firstEcho = true;
    say('Underneath the echo, a quieter voice was there all along.', 4.5);
  }
}

function clearLedger() {
  const L = ledger;
  L.fade = 0.001; L.owed = 0;
  save.ledger = true; writeSave();
  words.push({ text: 'nothing owed', x: L.x + 9, y: L.y - 6, t: 0, warm: true });
  for (let i = 0; i < 18; i++) particles.push({ x: L.x + 9, y: L.y + 6, vx: (Math.random() - 0.5) * 90, vy: -Math.random() * 60, life: 2.5, max: 2.5, color: i % 2 ? C.sandDayDeep : C.pearl, page: true });
  tallies.forEach(t => t.dead = true);
  tone(392, 1, 0.05); tone(587, 1.4, 0.04);
  say('The pages blow away down the beach. Nobody was keeping score but the Ledger.', 5);
}

function hurt(fromX) {
  const p = player;
  if (p.inv > 0) return;
  p.light--; p.inv = 1.3;
  p.vx = Math.sign(p.x - fromX || -1) * 80; p.vy = -90; p.ground = false;
  tone(140, 0.5, 0.05, 'triangle', -40); buzz(40);
  if (p.light <= 0) { state = 'rest'; restT = 0; }
}

function updateEchoes(dt) {
  const p = player;
  for (const e of echoes) {
    if (e.gone) continue;
    if (e.fade > 0) { e.fade += dt; if (e.fade > 1.2) e.gone = true; continue; }
    e.hurt = Math.max(0, e.hurt - dt);
    const dx = p.x - e.x;
    const near = Math.abs(dx) < 100;
    if (near) {
      if (!flags.echoName) { flags.echoName = true; say("Echoes. They use your voice, but they aren't you.", 4); }
      e.speak += dt;
      e.vx = lerp(e.vx, Math.sign(dx) * 18, dt * 2);
    } else {
      e.vx = lerp(e.vx, Math.sign(e.homeX - e.x) * 8, dt);
    }
    e.x += e.vx * dt;
    e.y = GROUND - 19 + Math.sin(time * 2 + e.id) * 1.5;
    if (overlap(p, e)) hurt(e.x + e.w / 2);
  }
}

function updateLedger(dt) {
  const L = ledger, p = player;
  if (L.gone) return;
  if (L.fade > 0) { L.fade += dt; if (L.fade > 1.5) L.gone = true; return; }
  L.hurt = Math.max(0, L.hurt - dt);
  L.x = L.homeX + Math.sin(time * 0.6) * 22;
  L.y = GROUND - 50 + Math.sin(time * 1.7) * 4;
  const dist = Math.abs(p.x - L.x);
  if (dist < 150) {
    once('ledger', 'The Ledger. It keeps count of everything it thinks you owe.', 4.5);
    L.throwT -= dt;
    if (L.throwT <= 0) {
      L.throwT = 1.9;
      L.owed += 37 + Math.floor(Math.random() * 90);
      const tx = p.x + p.w / 2, cx = L.x + 9, flight = 1.1;
      tallies.push({ x: cx, y: L.y + 8, vx: (tx - cx) / flight, vy: -70, t: 0 });
      tone(180, 0.2, 0.03, 'square');
    }
  }
}

function updateTallies(dt) {
  for (const t of tallies) {
    if (t.dead) continue;
    t.t += dt; t.vy += 130 * dt; t.x += t.vx * dt; t.y += t.vy * dt;
    if (t.y > GROUND) { t.dead = true; burst(t.x, GROUND - 1, 4, C.printDay); }
    if (overlap(player, { x: t.x - 3, y: t.y - 2, w: 6, h: 5 })) { t.dead = true; hurt(t.x); }
  }
  tallies = tallies.filter(t => !t.dead);
}

function burst(x, y, n, color) {
  for (let i = 0; i < n; i++) particles.push({ x, y, vx: (Math.random() - 0.5) * 60, vy: -Math.random() * 50, life: 0.8, max: 0.8, color });
}
function updateParticles(dt) {
  for (const q of particles) {
    q.life -= dt; q.vy += (q.page ? 20 : 90) * dt; q.x += q.vx * dt; q.y += q.vy * dt;
    if (q.page) q.vx += 30 * dt;
  }
  particles = particles.filter(q => q.life > 0);
  for (const w of words) w.t += dt;
  words = words.filter(w => w.t < 4);
  for (const s of shineFx) s.t += dt;
  shineFx = shineFx.filter(s => s.t < 0.35);
}

// ---------------------------------------------------------------- resting when the light runs out

function updateRest(dt) {
  restT += dt;
  if (restT > 0.2 && restT - dt <= 0.2) {
    say('The armor kneels. That is allowed. Rest, then try again from the warm stones.', 4.5);
  }
  if (restT > 4.2) {
    const p = player;
    p.x = save.possessed ? spawnPoints[save.cp] : 150; p.y = GROUND - 15; p.vx = p.vy = 0;
    p.light = p.max; p.inv = 2;
    tallies = [];
    for (const e of echoes) if (!e.gone) { e.x = e.homeX; e.hp = 2; }
    if (!ledger.gone) ledger.hp = 5;
    camX = clamp(p.x - W * 0.4, 0, LEVEL_END - W);
    state = 'play';
  }
}

// ---------------------------------------------------------------- the breathing restpoint

function startBreath(i) {
  state = 'breath';
  breath = { i, t: -2, taps: [], judged: new Set(), rounds: 3, flash: 0, flashGood: false, msg: '' };
  player.vx = 0;
}
function ringAt(t) {
  const c = ((t % BREATH) + BREATH) % BREATH;
  if (c < INHALE) return { r: lerp(8, 28, ease(c / INHALE)), inhale: true };
  return { r: lerp(28, 8, ease((c - INHALE) / (BREATH - INHALE))), inhale: false };
}
function updateBreath(dt) {
  const b = breath;
  const before = b.t;
  b.t += dt;
  b.flash = Math.max(0, b.flash - dt);
  // a soft cue each time the breath turns
  if (before > 0 && ringAt(before).inhale !== ringAt(b.t).inhale) {
    buzz(12);
    tone(ringAt(b.t).inhale ? 294 : 392, 0.6, 0.03);
  }
  if (pressed.any && b.t > -1) {
    // the turns are at 4, 10, 14, 20, 24, 30 seconds
    let best = null, bestD = 99;
    for (let r = 0; r < b.rounds; r++) for (const at of [r * BREATH + INHALE, (r + 1) * BREATH]) {
      const d = Math.abs(b.t - at);
      if (d < bestD) { bestD = d; best = at; }
    }
    if (bestD < 0.75 && !b.judged.has(best)) {
      b.judged.add(best);
      b.flash = 0.6; b.flashGood = true;
      player.light = Math.min(player.max, player.light + 1);
      tone(523, 0.6, 0.04); tone(659, 0.9, 0.025);
    } else if (!b.judged.has(best)) {
      b.flash = 0.4; b.flashGood = false;
    }
  }
  if (b.t >= b.rounds * BREATH) endBreath(false);
}
function endBreath(skipped) {
  const i = breath.i;
  flags.breathedOnce = true;
  if (!save.rests.includes(i)) save.rests.push(i);
  save.cp = Math.max(save.cp, i + 1);
  save.ease = save.rests.length;
  player.light = player.max;
  writeSave();
  state = 'play';
  say(skipped ? 'Even a short rest counts.' : 'You rested. That counts.', 3);
  say('The armor feels a little lighter now. You are learning how to move in it.', 4.5);
}

// ---------------------------------------------------------------- the end of the shore

function updateEnd(dt) {
  endT += dt;
  const p = player;
  if (p.x < END_X + 30) { p.x += 20 * dt; p.walk += 20 * dt; p.face = 1; }
  camX = lerp(camX, clamp(p.x - W * 0.5, 0, LEVEL_END - W), dt * 2);
  const beats = [
    [1.5, 'The sun comes up over the water.'],
    [6, 'It has come up before. You have watched it go down before, too.'],
    [11, 'It is allowed to rise anyway.'],
    [16, 'Your footprints are all still there, every one of them.'],
  ];
  for (const [at, text] of beats) if (endT > at) once('end' + at, text, 4.6);
  if (endT > 21 && document.getElementById('ending').hidden) {
    document.getElementById('ending').hidden = false;
    document.body.classList.add('menu');
  }
}

// ---------------------------------------------------------------- drawing

function draw() {
  const p = dawn();
  drawSky(p);
  drawSea(p);
  drawSand(p);
  drawDecor(p);
  drawRocks(p);
  drawRestpoints(p);
  drawPrints(p);
  if (state !== 'menu') {
    drawEchoes();
    drawLedger();
    if (intro) drawIntro(); else drawPlayer();
    drawTallies();
  } else {
    drawFloatingOrb(110 + camX, GROUND - 30 + Math.sin(time * 2) * 2, 1);
  }
  drawWater(p);
  drawParticles();
  drawShine();
  if (state === 'breath') drawBreath();
  if (state === 'rest') { g.fillStyle = 'rgba(11,15,34,' + clamp(Math.min(restT, 4.2 - restT) / 1.2, 0, 0.75) + ')'; g.fillRect(0, 0, W, H); }
  if (state !== 'menu' && !intro) drawHud();

  vctx.imageSmoothingEnabled = false;
  vctx.drawImage(low, 0, 0, view.width, view.height);
  drawWords();
  drawCaption();
}

function drawSky(p) {
  const top = gradient([[0, '#0b0f22'], [0.55, '#2a2f5e'], [0.85, '#6f7fc4'], [1, '#8fb3e8']], p);
  const bottom = gradient([[0, '#1f2a55'], [0.5, '#8a6fb0'], [0.8, '#e9a07e'], [1, '#f6c38b']], p);
  // banded, like the app's layered sunset, but in pixels
  const bands = 10;
  for (let i = 0; i < bands; i++) {
    const y0 = Math.floor((HORIZON / bands) * i), y1 = Math.floor((HORIZON / bands) * (i + 1));
    g.fillStyle = mix(rgbHex(top), rgbHex(bottom), i / (bands - 1));
    g.fillRect(0, y0, W, y1 - y0);
    // a dithered seam between bands
    if (i < bands - 1) {
      g.fillStyle = mix(rgbHex(top), rgbHex(bottom), (i + 1) / (bands - 1));
      for (let x = (i % 2); x < W; x += 2) g.fillRect(x, y1 - 1, 1, 1);
    }
  }
  // stars fade as morning comes
  const starA = clamp(1 - p * 1.6, 0, 1);
  if (starA > 0) for (const s of stars) {
    const x = ((s.x - camX * 0.05) % 340 + 340) % 340;
    if (x > W) continue;
    const tw = 0.5 + 0.5 * Math.sin(time * 1.3 + s.tw);
    g.globalAlpha = starA * (0.4 + 0.6 * tw);
    px(x, s.y, C.orbLight);
  }
  g.globalAlpha = 1;
  // the sun, rising out of the sea
  const sunY = lerp(HORIZON + 18, 28, clamp((p - 0.45) / 0.55, 0, 1));
  const sunX = W * 0.72 - camX * 0.02 + 40;
  if (sunY < HORIZON + 16) {
    disc(sunX, sunY, 16, 'rgba(246,195,139,0.18)');
    disc(sunX, sunY, 13, 'rgba(246,195,139,0.3)');
    disc(sunX, sunY, 10, C.emberDeep);
    disc(sunX, sunY, 9, C.ember);
    disc(sunX - 2, sunY - 2, 4, '#fbe0bd');
  }
  // far clouds
  for (let i = 0; i < 5; i++) {
    const cx = ((i * 97 - camX * 0.1 - time * 1.5) % 360 + 360) % 360 - 60;
    const cy = 18 + i * 9;
    g.fillStyle = gradient([[0, '#1c2448'], [0.6, '#b98aa6'], [1, '#fbe6d0']], p);
    g.globalAlpha = 0.5;
    g.fillRect(Math.round(cx), cy, 34 + i * 4, 2);
    g.fillRect(Math.round(cx) + 6, cy - 1, 18, 1);
    g.globalAlpha = 1;
  }
}
function rgbHex(c) {
  if (c[0] === '#') return c;
  const m = c.match(/\d+/g).map(Number);
  return '#' + m.map(v => v.toString(16).padStart(2, '0')).join('');
}
function disc(cx, cy, r, color) {
  g.fillStyle = color;
  for (let y = -r; y <= r; y++) {
    const w = Math.floor(Math.sqrt(r * r - y * y));
    g.fillRect(Math.round(cx - w), Math.round(cy + y), w * 2 + 1, 1);
  }
}

function drawSea(p) {
  const deep = gradient([[0, '#141b3a'], [0.6, '#2b3f6e'], [1, C.sea]], p);
  const light = gradient([[0, '#2a3566'], [0.6, '#6c7fb6'], [1, C.seaLight]], p);
  g.fillStyle = deep; g.fillRect(0, HORIZON, W, GROUND - HORIZON);
  for (let y = HORIZON + 2; y < GROUND - 4; y += 4) {
    const off = (time * (6 + y * 0.1) - camX * 0.3 * ((y - HORIZON) / 40)) % 16;
    g.fillStyle = light;
    g.globalAlpha = 0.35;
    for (let x = -16; x < W; x += 16) g.fillRect(Math.round(x + off + (y % 8)), y, 5, 1);
  }
  g.globalAlpha = 1;
  // the sun's path on the water
  if (p > 0.5) {
    const sunX = W * 0.72 - camX * 0.02 + 40;
    g.globalAlpha = (p - 0.5) * 1.6;
    for (let y = HORIZON + 1; y < GROUND - 4; y += 2) {
      const w = 2 + (y - HORIZON) * 0.25 + Math.sin(time * 3 + y) * 2;
      px(sunX - w / 2, y, C.ember, Math.max(1, w), 1);
    }
    g.globalAlpha = 1;
  }
  // a soft line of foam where sea meets sand, moving with the breath
  const swell = Math.sin((2 * Math.PI * time) / BREATH) * 1.5;
  g.fillStyle = gradient([[0, '#5a6d9a'], [1, C.foam]], p);
  for (let x = 0; x < W; x++) {
    if (hash(Math.floor(x + camX)) < 0.7) g.fillRect(x, Math.round(GROUND - 3 + swell * 0.5 + Math.sin((x + camX) * 0.2 + time) * 0.6), 1, 1);
  }
}

function drawSand(p) {
  const top = mix(C.sandNight, C.sandDay, p), deep = mix(C.sandNightDeep, C.sandDayDeep, p);
  g.fillStyle = top; g.fillRect(0, GROUND, W, H - GROUND);
  g.fillStyle = deep; g.fillRect(0, GROUND + 10, W, H - GROUND - 10);
  for (let x = 0; x < W; x += 2) if (hash(Math.floor(x + camX) * 1.7) < 0.5) px(x, GROUND + 10 - 1, deep);
  // grain
  const grain = mix(C.printNight, C.printDay, p);
  for (let i = 0; i < 90; i++) {
    const wx = Math.floor(camX / 4) * 4 + i * 3;
    const x = wx - camX, y = GROUND + 2 + Math.floor(hash(wx) * (H - GROUND - 3));
    if (hash(wx + 0.3) < 0.45) px(x, y, grain);
  }
}

function drawDecor(p) {
  const shellPal = { c: mix('#9c8d74', '#fffaf2', p), d: mix('#5c5040', C.printDay, p) };
  for (const d of decorations) {
    const x = Math.round(d.x - camX);
    if (x < -10 || x > W + 10) continue;
    if (d.kind === 'shell') sprite(SHELL, shellPal, x, GROUND + 3 + Math.floor(d.seed * 14));
    else if (d.kind === 'weed') {
      const c = mix('#24302a', '#5f8466', p);
      for (let i = 0; i < 5; i++) px(x + i + Math.round(Math.sin(time + i) * 0.5), GROUND + 6 + Math.floor(d.seed * 10) + (i % 2), c);
    } else {
      const c = mix('#3a3128', '#8a7458', p);
      px(x, GROUND + 4 + Math.floor(d.seed * 12), c, 10, 2);
      px(x + 2, GROUND + 3 + Math.floor(d.seed * 12), c, 3, 1);
    }
  }
}

function drawRocks(p) {
  const body = mix('#2e3240', '#6b7383', p), top = mix('#4a4f5e', '#9aa3b2', p), dark = mix('#1c1f29', '#4a5160', p);
  for (const r of rocks) {
    const x = Math.round(r.x - camX);
    if (x > W || x + r.w < 0) continue;
    g.fillStyle = body; g.fillRect(x + 1, r.y, r.w - 2, r.h);
    g.fillRect(x, r.y + 2, r.w, r.h - 2);
    g.fillStyle = top; g.fillRect(x + 2, r.y, r.w - 4, 2);
    g.fillStyle = dark; g.fillRect(x, GROUND - 2, r.w, 2);
    for (let i = 0; i < r.w; i += 5) px(x + i + 2, r.y + 4 + (i % 3) * 2, dark);
  }
}

function drawRestpoints(p) {
  restpoints.forEach((r, i) => {
    const x = Math.round(r.x - camX);
    if (x < -20 || x > W + 20) return;
    const stone = mix('#3a3f4c', '#8a90a0', p);
    g.fillStyle = stone;
    g.fillRect(x - 6, GROUND - 4, 12, 4);
    g.fillRect(x - 4, GROUND - 8, 8, 4);
    g.fillRect(x - 2, GROUND - 11, 5, 3);
    const used = save && save.rests.includes(i);
    const breathe = 0.5 + 0.5 * Math.sin((2 * Math.PI * time) / BREATH);
    const glow = used ? C.orbLight : C.ember;
    g.globalAlpha = 0.25 + breathe * 0.25;
    disc(x, GROUND - 15, 6, glow);
    g.globalAlpha = 1;
    disc(x, GROUND - 15, 2, glow);
  });
}

function drawPrints(p) {
  const dry = mix(C.printNight, C.printDay, p), wet = mix(C.wetNight, C.wet, p);
  for (const pr of prints) {
    const x = Math.round(pr.x - camX);
    if (x < -4 || x > W + 4) continue;
    const y = GROUND + (pr.left ? 2 : 4);
    const c = pr.wet > 0 ? mix(rgbHex(dry), rgbHex(wet), pr.wet) : dry;
    px(x, y, c, 2, 2);
    px(x + (pr.left ? 0 : 1), y - 1, c, 1, 1);
    if (pr.wet > 0.6 && Math.sin(time * 4 + pr.x) > 0.9) px(x + 1, y - 1, C.foam); // a little shimmer, never erased
  }
}

function drawWater(p) {
  const body = gradient([[0, '#1f3a5a'], [1, C.sea]], p), edge = gradient([[0, '#7fa2c4'], [1, C.foam]], p);
  for (const z of tides) {
    const x0 = Math.max(0, Math.floor(z.x0 - camX)), x1 = Math.min(W, Math.ceil(z.x1 - camX));
    if (x1 <= 0 || x0 >= W) continue;
    for (let x = x0; x < x1; x++) {
      const lv = waterAt(x + camX);
      if (lv < 0.3) continue;
      const wave = Math.sin((x + camX) * 0.25 + time * 3) * 0.7;
      const top = Math.round(GROUND - lv + wave);
      g.globalAlpha = 0.72;
      g.fillStyle = body; g.fillRect(x, top, 1, GROUND - top + 4);
      g.globalAlpha = 0.95;
      g.fillStyle = edge; g.fillRect(x, top, 1, 1);
    }
    g.globalAlpha = 1;
  }
}

function drawFloatingOrb(wx, wy, bright) {
  const x = wx - camX, y = wy;
  const pulse = 0.5 + 0.5 * Math.sin((2 * Math.PI * time) / BREATH);
  g.globalAlpha = 0.18 + 0.1 * pulse; disc(x, y, 7 + pulse, C.orbGlow);
  g.globalAlpha = 0.5; disc(x, y, 4, C.orbGlow);
  g.globalAlpha = 1; disc(x, y, 3, mix(C.orbGlow, C.orbLight, bright));
  px(x - 1, y - 1, '#ffffff', 1, 1);
}

function drawIntro() {
  const it = intro, ax = 150 - camX;
  // the armor, lying in the sand, then standing up around the orb
  let angle = Math.PI / 2;
  if (it.phase === 'rise') angle = lerp(Math.PI / 2, 0, ease(clamp(it.t / 1.2, 0, 1)));
  g.save();
  g.translate(Math.round(ax), GROUND);
  g.rotate(-angle);
  sprite(ARMOR[0], armorPal(it.phase === 'float' ? '#0b0f22' : C.orbLight), -6, -16);
  g.restore();
  if (it.phase !== 'rise') drawFloatingOrb(it.orbX, it.orbY, it.phase === 'enter' ? 1 : 0.6);
}

function drawPlayer() {
  const p = player;
  if (p.inv > 0 && Math.floor(p.inv * 10) % 2 === 0 && state === 'play') return;
  const bright = p.light / p.max;
  const glow = mix('#2a3566', C.orbLight, bright);
  const pal = armorPal(glow);
  const x = p.x - camX - 2, y = p.y - 1;
  let rows;
  if (state === 'rest' || (state === 'end' && endT > 3)) rows = ARMOR_KNEEL;
  else if (!p.ground) rows = ARMOR[1];
  else if (Math.abs(p.vx) > 2 || state === 'end') rows = ARMOR[[0, 1, 0, 2][Math.floor(p.walk / 5) % 4]];
  else rows = ARMOR[0];
  const yy = rows === ARMOR_KNEEL ? y + 4 : y;
  // the orb's light leaks out around the visor
  const v = { x: p.x - camX + p.w / 2 + p.face * 2, y: yy + 4 };
  sprite(rows, pal, x, yy, p.face < 0);
  // the orb's light, a pixel of it shining through the visor's slit
  if (bright > 0.4 && Math.sin((2 * Math.PI * time) / BREATH) > 0) px(v.x + (p.face > 0 ? 0 : -1), v.y - 1, '#ffffff');
  // at the end, the orb comes out a little to see the sun
  if (state === 'end' && endT > 8) {
    const rise = clamp((endT - 8) / 4, 0, 1);
    drawFloatingOrb(p.x + p.w / 2 + 2, yy + 3 - rise * 10, 1);
  }
}

// Echoes are smeared copies of the armor, in dusk colors, that never hold still.
function drawEchoes() {
  for (const e of echoes) {
    if (e.gone) continue;
    const a = e.fade > 0 ? clamp(1 - e.fade / 1.2, 0, 1) : 1;
    const x = Math.round(e.x - camX), y = Math.round(e.y);
    if (x < -20 || x > W + 20) continue;
    const face = player.x < e.x ? -1 : 1;
    const rows = ARMOR[Math.floor(time * 3 + e.id) % 3];
    g.globalAlpha = 0.85 * a;
    for (let r = 0; r < rows.length; r++) {
      const jitter = Math.round(Math.sin(time * 9 + r * 1.7 + e.id) * (r % 3 === 0 ? 1.4 : 0.6));
      for (let c = 0; c < 12; c++) {
        const ch = rows[r][face < 0 ? 11 - c : c];
        if (ch === '.') continue;
        let color = ch === 'a' ? '#1a1430' : (ch === 'c' ? '#6b5590' : '#3d2f5c');
        if (ch === 'v' || ch === 'o' || ch === 'O') color = '#0b0f22';
        if (e.hurt > 0) color = C.duskLight;
        px(x - 1 + c + jitter, y + r, color);
      }
    }
    // two hollow eyes, and a mouth that opens as it talks
    const ex = x + (face > 0 ? 5 : 3);
    px(ex, y + 3, '#c0605a'); px(ex + 2, y + 3, '#c0605a');
    const open = Math.max(0, Math.sin(e.speak * 5)) * 2;
    if (open > 0.5) px(ex + 1, y + 5, '#0b0f22', 1, Math.round(open));
    // drips falling off it
    for (let d = 0; d < 3; d++) {
      const t = (time * 0.8 + d * 0.33 + e.id * 0.2) % 1;
      px(x + 2 + d * 3, y + 16 + t * 6, '#3d2f5c');
    }
    g.globalAlpha = 1;
  }
}

// The Ledger: an open book with teeth along its pages, tallies on one side and an eye on the other.
function drawLedger() {
  const L = ledger;
  if (L.gone) return;
  const a = L.fade > 0 ? clamp(1 - L.fade / 1.5, 0, 1) : 1;
  const x = Math.round(L.x - camX), y = Math.round(L.y);
  if (x < -30 || x > W + 30) return;
  g.globalAlpha = a;
  const paper = L.hurt > 0 ? C.pearl : '#d8c7a6', shade = '#a8906d', ink = '#8a3b3b';
  const flap = Math.round(Math.sin(time * 6) * 1.5);
  // pages
  px(x, y + flap, paper, 8, 12 - flap);
  px(x + 10, y + flap, paper, 8, 12 - flap);
  px(x + 8, y - 1, '#4a3b2a', 2, 14); // spine
  px(x, y + 11, shade, 18, 1);
  // teeth along the top and bottom edges
  for (let i = 0; i < 18; i += 2) { px(x + i, y - 1 + flap, '#efe3d1'); px(x + i + 1, y + 12, '#efe3d1'); }
  // tallies on the left page
  for (let row = 0; row < 3; row++) for (let i = 0; i < 4; i++) px(x + 1 + i * 2 - (row === 2 && i > 1 ? 9 : 0), y + 2 + row * 3 + flap, ink, 1, 2);
  // the eye on the right page, watching you
  const look = clamp((player.x - L.x) / 60, -1, 1);
  disc(x + 14, y + 6, 3, '#efe3d1');
  px(x + 13 + Math.round(look * 1.5), y + 5, C.emberDeep, 2, 2);
  px(x + 13 + Math.round(look * 1.5), y + 5, '#0b0f22', 1, 1);
  g.globalAlpha = 1;
}

function drawTallies() {
  const pal = { t: '#8a3b3b', s: '#c0605a' };
  for (const t of tallies) sprite(TALLY, pal, t.x - camX - 3, t.y - 2);
}

function drawParticles() {
  for (const q of particles) {
    g.globalAlpha = clamp(q.life / q.max, 0, 1);
    px(q.x - camX, q.y, q.color, q.page ? 2 : 1, 1);
  }
  g.globalAlpha = 1;
}

function drawShine() {
  for (const s of shineFx) {
    const r = 6 + (s.t / 0.35) * 24;
    g.globalAlpha = 1 - s.t / 0.35;
    const n = Math.floor(r * 2.2);
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2;
      px(s.x - camX + Math.cos(a) * r, s.y + Math.sin(a) * r, i % 3 ? C.orbLight : C.ember);
    }
  }
  g.globalAlpha = 1;
}

function drawBreath() {
  const b = breath;
  g.fillStyle = 'rgba(11,15,34,0.55)'; g.fillRect(0, 0, W, H);
  const cx = W / 2, cy = H / 2 + 2;
  const { r } = ringAt(Math.max(0, b.t));
  // the guide circle at full breath, and the ring that breathes
  g.globalAlpha = 0.25;
  ring(cx, cy, 28, C.orbLight);
  ring(cx, cy, 8, C.orbLight);
  g.globalAlpha = 1;
  disc(cx, cy, Math.max(2, r * 0.45), 'rgba(79,123,224,0.35)');
  ring(cx, cy, r, b.flash > 0 ? (b.flashGood ? C.ember : C.duskLight) : C.orbLight);
  if (b.flash > 0 && b.flashGood) { g.globalAlpha = b.flash; ring(cx, cy, r + 3, C.ember); g.globalAlpha = 1; }
  drawFloatingOrb(cx + camX, cy, 1);
}
function ring(cx, cy, r, color) {
  const n = Math.max(12, Math.floor(r * 6.5));
  g.fillStyle = color;
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    g.fillRect(Math.round(cx + Math.cos(a) * r), Math.round(cy + Math.sin(a) * r), 1, 1);
  }
}

function drawHud() {
  const p = player;
  for (let i = 0; i < p.max; i++) {
    const x = 6 + i * 8, y = 6;
    if (i < p.light) { disc(x, y, 3, C.orbGlow); disc(x, y, 2, C.orbLight); px(x - 1, y - 1, '#fff'); }
    else { disc(x, y, 3, 'rgba(42,53,102,0.8)'); }
  }
}

// ---------------------------------------------------------------- crisp text on top

function text(str, x, y, size, color, opts = {}) {
  vctx.font = (opts.italic ? 'italic ' : '') + (opts.weight || 500) + ' ' + Math.round(size * k) + 'px ' + (opts.mono ? 'ui-monospace, Menlo, Consolas, monospace' : 'ui-serif, Georgia, serif');
  vctx.textAlign = opts.align || 'center';
  vctx.textBaseline = 'middle';
  if (opts.shadow !== false) { vctx.fillStyle = 'rgba(11,15,34,0.85)'; vctx.fillText(str, x * k + k * 0.5, y * k + k * 0.5); }
  vctx.fillStyle = color;
  vctx.fillText(str, x * k, y * k);
}

function wrap(str, maxW, size) {
  vctx.font = '500 ' + Math.round(size * k) + 'px ui-serif, Georgia, serif';
  const out = []; let line = '';
  for (const w of str.split(' ')) {
    const tryLine = line ? line + ' ' + w : w;
    if (vctx.measureText(tryLine).width > maxW * k && line) { out.push(line); line = w; } else line = tryLine;
  }
  if (line) out.push(line);
  return out;
}

function drawWords() {
  if (state === 'menu') return;
  // what the echoes say, above them
  for (const e of echoes) {
    if (e.gone || e.fade > 0 || Math.abs(player.x - e.x) > 100) continue;
    const show = Math.sin(e.speak * 1.3) > -0.2;
    if (!show) continue;
    const jitter = Math.sin(time * 20 + e.id) * 0.4;
    text(e.words[0], e.x - camX + 5 + jitter, e.y - 6, 6, '#b9a2db', { mono: true });
  }
  if (!ledger.gone && Math.abs(player.x - ledger.x) < 170) {
    text('owed: ' + ledger.owed.toLocaleString(), ledger.x - camX + 9, ledger.y - 7, 5.5, '#e9785e', { mono: true });
  }
  // kinder words rising where something was cleared
  for (const w of words) {
    const a = w.t < 0.4 ? w.t / 0.4 : clamp((4 - w.t) / 1, 0, 1);
    vctx.globalAlpha = a;
    text(w.text, w.x - camX, w.y - w.t * 6, 7, C.ember, { italic: true, weight: 600 });
    vctx.globalAlpha = 1;
  }
  if (state === 'play' && flags.nearRest !== undefined && !intro) {
    const r = restpoints[flags.nearRest];
    if (Math.abs(player.x + player.w / 2 - r.x) < 10) text(usedTouch ? 'resting stones. ✦ to rest' : 'resting stones. X to rest', r.x - camX, GROUND - 28, 5.5, C.orbLight, { mono: true });
  }
  if (state === 'breath') {
    const b = breath;
    const label = b.t < 0 ? 'breathe with the ring' : (ringAt(b.t).inhale ? 'breathe in…' : 'breathe out…');
    text(label, W / 2, 14, 8, '#eef2ff', { weight: 600 });
    const how = !flags.breathedOnce && b.t < BREATH ? 'tap whenever the ring turns · ' : '';
    text(b.t < 0 ? 'warm stones. rest a moment.' : how + 'breath ' + Math.min(b.rounds, Math.floor(b.t / BREATH) + 1) + ' of ' + b.rounds, W / 2, H - 8, 6, '#9cc2ff');
    text('skip ›', W - 6, 10, 6, '#b9a2db', { align: 'right' });
    if (b.flash > 0) text(b.flashGood ? 'there' : 'any breath is fine', W / 2, H - 18, 6, b.flashGood ? C.ember : C.duskLight, { italic: true });
  }
}

function drawCaption() {
  if (!caption || state === 'breath') return;
  const c = caption;
  const a = clamp(Math.min(c.t / 0.5, (c.dur - c.t) / 0.6), 0, 1);
  const lines = wrap(c.text, W - 40, 7.5);
  const y0 = state === 'breath' ? 34 : 22;
  vctx.globalAlpha = a * 0.6;
  vctx.fillStyle = '#0b0f22';
  vctx.fillRect(14 * k, (y0 - 7) * k, (W - 28) * k, (lines.length * 10 + 4) * k);
  vctx.globalAlpha = a;
  lines.forEach((l, i) => text(l, W / 2, y0 + i * 10, 7.5, '#eef2ff', { italic: true, shadow: false }));
  vctx.globalAlpha = 1;
}

// ---------------------------------------------------------------- loop and menus

let last = performance.now();
function frame(now) {
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;
  if (state === 'play' && !intro) flags.nearRest = undefined;
  // pressing ✦ at a used restpoint rests again
  if (state === 'play' && !intro && pressed.shine) {
    for (let i = 0; i < restpoints.length; i++) {
      if (Math.abs(player.x + player.w / 2 - restpoints[i].x) < 10 && save.rests.includes(i) && player.ground) { pressed.shine = false; startBreath(i); }
    }
  }
  update(dt);
  draw();
  requestAnimationFrame(frame);
}

function showMenu() {
  state = 'menu';
  document.body.classList.add('menu');
  document.getElementById('menu').hidden = false;
  const s = loadSave();
  document.getElementById('btn-continue').hidden = !(s && s.possessed);
  document.getElementById('btn-begin').textContent = s && s.possessed ? 'begin again' : 'begin';
  document.getElementById('menu-hint').textContent =
    'A small light finds a suit of armor on a night beach and learns to walk in it. There is no game over: when your light runs out, you rest and try again.';
}
document.getElementById('btn-begin').addEventListener('click', () => { unlockAudio(); startGame(false); });
document.getElementById('btn-continue').addEventListener('click', () => { unlockAudio(); startGame(true); });
document.getElementById('btn-again').addEventListener('click', () => { showMenu(); });

save = freshSave();
prints = []; echoes = []; ledger = { gone: true }; tallies = []; particles = []; words = []; shineFx = [];
player = { x: 0, y: 0, w: 8, h: 15, light: 5, max: 5 };
showMenu();
requestAnimationFrame(frame);

// for automated playtests
window.__game = { get state() { return state; }, get player() { return player; }, get save() { return save; }, keys, pressed, startGame, startBreath, get echoes() { return echoes; }, get ledger() { return ledger; }, get intro() { return intro; } };
