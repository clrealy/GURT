"use strict";
// what every page has: the theme, the sounds, the copy buttons, which system this is
const REPO = "clrealy/GURT", BRANCH = "main";
const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)];
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const flash = (b, t) => { const o = b.dataset.was || (b.dataset.was = b.textContent); b.textContent = t; clearTimeout(b.flashing); b.flashing = setTimeout(() => { b.textContent = o; }, 1400); };
const copyText = async (b, text) => { try { await navigator.clipboard.writeText(text); flash(b, "copied ✓"); } catch { flash(b, "select it"); } };
document.addEventListener("click", e => { const b = e.target.closest(".cmdbox .copy"); if (b) copyText(b, b.previousElementSibling.textContent); });
// → win | cros | bsd | mac | linux | ""
const SYSTEM = (() => {
  const ua = navigator.userAgent, all = ((navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "") + " " + ua;
  return /CrOS|Chrome ?OS/i.test(all) ? "cros" : /Android|iPhone|iPad/i.test(ua) ? "" : /Windows|\bWin/i.test(all) ? "win" : /Mac/i.test(all) ? "mac"
    : /FreeBSD|OpenBSD|NetBSD|DragonFly/i.test(all) ? "bsd" : /Linux|X11/i.test(all) ? "linux" : "";
})();
// ── sfx: tiny synth bleeps (WebAudio, no sound files), button mutes them ──
const SFX = (() => {
  let ctx = null, on = (() => { try { return localStorage.getItem("gurt-sfx") !== "off"; } catch { return true; } })();
  const tone = (f, t, dur, type = "square", vol = 0.05, f2 = 0) => {
    const o = ctx.createOscillator(), g = ctx.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t); if (f2) o.frequency.exponentialRampToValueAtTime(f2, t + dur);
    g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(ctx.destination); o.start(t); o.stop(t + dur + 0.02);
  };
  const sounds = {
    click:   t => tone(620, t, 0.045, "square", 0.03),
    tick:    t => tone(700 + Math.random() * 600, t, 0.03, "square", 0.025),
    jackpot: t => [523, 659, 784, 1047, 1319].forEach((f, i) => tone(f, t + i * 0.08, 0.18, "triangle", 0.06)),
    copy:    t => { tone(988, t, 0.06, "sine", 0.06); tone(1480, t + 0.06, 0.1, "sine", 0.06); },
    pick:    t => tone(660, t, 0.07, "triangle", 0.05, 990),
    unpick:  t => tone(660, t, 0.07, "triangle", 0.05, 440),
    ok:      t => [784, 1047, 1568].forEach((f, i) => tone(f, t + i * 0.07, 0.14, "triangle", 0.06)),
    err:     t => { tone(196, t, 0.18, "sawtooth", 0.05); tone(147, t + 0.16, 0.28, "sawtooth", 0.05); },
    theme:   t => tone(300, t, 0.22, "sine", 0.05, 900),
    pop:     t => tone(400, t, 0.09, "sine", 0.07, 1200),
  };
  const play = name => {
    if (!on || !sounds[name]) return;
    try {
      ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
      if (ctx.state === "suspended") ctx.resume();
      sounds[name](ctx.currentTime);
    } catch {}
  };
  return { play, get on() { return on; }, set(v) { on = v; } };
})();
const SFX_ROLES = {lotto: "", sfxbtn: "", musicbtn: "", themebtn: "theme"};
document.addEventListener("click", e => {
  const b = e.target.closest("button, a.pkg"); if (!b) return;
  const role = b.id in SFX_ROLES ? SFX_ROLES[b.id] : b.matches(".copy, [data-copies]") ? "copy" : "click";
  if (role) SFX.play(role);
}, true);

// ── background music: an original chill shop-style bossa loop, synthesized live (no audio files) ──
const MUSIC = (() => {
  let ctx = null, master = null, timer = null, nextT = 0, step = 0, noise = null, on = (() => { try { return localStorage.getItem("gurt-music") === "on"; } catch { return false; } })();
  const BPM = 116, E = 60 / BPM / 2;                 // one eighth note
  const mtof = m => 440 * Math.pow(2, (m - 69) / 12);
  // 8 bars × 8 eighths. chords (midi), bass (midi per eighth or 0), melody (midi per eighth or 0)
  const CH = [[53,57,60,64],[50,53,57,60],[55,58,62,65],[48,52,55,58],[57,60,64,67],[50,54,57,60],[55,58,62,65],[48,52,55,58]];
  const ROOT = [41,38,43,36,45,38,43,36];
  const MEL = [
    72,0,76,0,79,77,76,0,   74,0,0,72,69,0,72,0,   70,0,74,0,77,0,76,74,   72,0,0,0,67,0,70,72,
    76,0,79,0,81,79,76,0,   78,0,76,74,72,0,0,74,  70,0,72,74,77,76,74,0,   72,0,0,0,0,0,0,0,
  ];
  const COMP = [0, 3, 6];                            // bossa-ish chord hits inside each bar
  const voice = (t, f, dur, vol, type, harm) => {
    const g = ctx.createGain(); g.connect(master);
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.008); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    [[1, 1], [harm, 0.25]].forEach(([mul, lv]) => {
      if (!mul) return;
      const o = ctx.createOscillator(), og = ctx.createGain(); o.type = type; o.frequency.value = f * mul; og.gain.value = lv;
      o.connect(og).connect(g); o.start(t); o.stop(t + dur + 0.05);
    });
  };
  const shaker = (t, vol) => {
    const s = ctx.createBufferSource(), g = ctx.createGain(), hp = ctx.createBiquadFilter();
    s.buffer = noise; hp.type = "highpass"; hp.frequency.value = 7000;
    g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.05);
    s.connect(hp).connect(g).connect(master); s.start(t); s.stop(t + 0.06);
  };
  const schedule = () => {
    if (nextT < ctx.currentTime - 0.3) nextT = ctx.currentTime + 0.05;   // timers got throttled: pick the beat back up instead of blasting every missed note
    while (nextT < ctx.currentTime + 0.2) {
      const bar = Math.floor(step / 8) % 8, e = step % 8, t = nextT;
      if (COMP.includes(e)) CH[bar].forEach(m => voice(t, mtof(m), 0.55, 0.018, "sine", 2));       // soft e-piano chords
      if (e === 0) voice(t, mtof(ROOT[bar]), 0.5, 0.07, "triangle", 0);                             // bass: root…
      if (e === 3) voice(t, mtof(ROOT[bar] + 7), 0.35, 0.05, "triangle", 0);                        // …fifth…
      if (e === 6) voice(t, mtof(ROOT[bar] + 12), 0.3, 0.045, "triangle", 0);                       // …octave
      const m = MEL[step % 64]; if (m) voice(t, mtof(m), 0.45, 0.045, "sine", 4);                   // vibraphone-ish melody
      shaker(t, e % 2 ? 0.02 : 0.012);
      nextT += E * (e % 2 ? 0.9 : 1.1);                                                             // a little swing
      step++;
    }
  };
  const start = () => {
    if (timer || !on) return;
    try {
      ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
      if (!master) {
        master = ctx.createGain(); master.gain.value = 0.55; master.connect(ctx.destination);
        noise = ctx.createBuffer(1, ctx.sampleRate * 0.1, ctx.sampleRate); const d = noise.getChannelData(0);
        for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
      }
      if (ctx.state === "suspended") ctx.resume();
      nextT = ctx.currentTime + 0.1; timer = setInterval(schedule, 40); schedule();
    } catch {}
  };
  const stop = () => { clearInterval(timer); timer = null; };
  // browsers only allow sound after you touch the page, so the first click starts it
  ["pointerdown", "mousedown", "click", "touchend", "keydown"].forEach(ev => addEventListener(ev, () => { if (on && !timer) start(); else if (on && ctx && ctx.state !== "running") ctx.resume(); }, true));
  // keep it looping: if the audio got paused behind our back (window hidden, system interrupted it), wake it back up
  setInterval(() => { if (on && timer && ctx && ctx.state !== "running") ctx.resume().catch(() => {}); }, 1000);
  document.addEventListener("visibilitychange", () => { if (!document.hidden && on && ctx) ctx.resume().catch(() => {}); });
  if (on) start();
  return { get on() { return on; }, set(v) { on = v; v ? start() : stop(); } };
})();
// on a phone the bar scrolls sideways: start where this page is
{ const n = $("nav"), a = $("nav [aria-current]"); if (a && n.scrollWidth > n.clientWidth) n.scrollLeft = a.offsetLeft - n.offsetLeft - 60; }

// ── the footer's switches (remembered in this browser) ──
const root = document.documentElement, keep = (k, v) => { try { localStorage.setItem(k, v); } catch {} };
const paint = () => {
  $("#themebtn").textContent = root.dataset.theme === "light" ? "dark mode" : "light mode";
  $("#sfxbtn").textContent = SFX.on ? "sounds: on" : "sounds: off";
  $("#musicbtn").textContent = MUSIC.on ? "music: on" : "music: off";
};
$("#themebtn").addEventListener("click", () => { root.dataset.theme = root.dataset.theme === "light" ? "dark" : "light"; keep("gurt-theme", root.dataset.theme); paint(); });
$("#sfxbtn").addEventListener("click", () => { SFX.set(!SFX.on); keep("gurt-sfx", SFX.on ? "on" : "off"); paint(); SFX.play("pop"); });
$("#musicbtn").addEventListener("click", () => { MUSIC.set(!MUSIC.on); keep("gurt-music", MUSIC.on ? "on" : "off"); paint(); });
paint();
