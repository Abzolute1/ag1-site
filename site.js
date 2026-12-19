// The tesseract, with the figure, shading and beat of the app's own spinner.
(function () {
  var canvas = document.getElementById('tess'), ctx = canvas.getContext('2d'), preference = matchMedia('(prefers-reduced-motion: reduce)'), still = preference.matches;
  if (!ctx) return;
  var TURNS = [[0, 1], [2, -1], [1, 1], [2, 1], [0, -1], [1, -1]], BEATS = [['T', 0.52], ['H', 0.32], ['T', 0.52], ['H', 0.32], ['F', 1.02], ['H', 0.62]], LOOP = 3.32, D = 8 / 3, R3 = Math.sqrt(3);
  function clamp(x) { return Math.min(1, Math.max(0, x)); }
  function firm(x) { return x < 0.5 ? 8 * x * x * x * x : 1 - Math.pow(-2 * x + 2, 4) / 2; }
  function soft(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; }
  function pose(time) {
    var loops = Math.floor(time / LOOP), r = time - loops * LOOP, turn = loops * 2;
    for (var i = 0; i < BEATS.length; i++) {
      var beat = BEATS[i][0], len = BEATS[i][1];
      if (r < len) { if (beat === 'T') { var t = TURNS[turn % TURNS.length]; return { fold: 0, axis: t[0], angle: t[1] * firm(r / len) * Math.PI / 2 }; } return { fold: beat === 'F' ? soft(r / len) * Math.PI / 2 : 0, axis: -1, angle: 0 }; }
      r -= len; if (beat === 'T') turn++;
    }
    return { fold: 0, axis: -1, angle: 0 };
  }
  function draw(time) {
    var size = canvas.width, p = still ? { fold: 0, axis: -1, angle: 0 } : pose(time), unit = size * 0.118, pts = [], edges = [];
    for (var i = 0; i < 16; i++) {
      var c = function (a) { return (i >> a) & 1 ? 1 : -1; }, z = c(2) * Math.cos(p.fold) - c(3) * Math.sin(p.fold), w = c(2) * Math.sin(p.fold) + c(3) * Math.cos(p.fold), f = D / (D - w), r = [c(0), c(1), z];
      if (p.axis >= 0) { var a = (p.axis + 1) % 3, b = (p.axis + 2) % 3, ra = r[a], rb = r[b]; r[a] = ra * Math.cos(p.angle) - rb * Math.sin(p.angle); r[b] = ra * Math.sin(p.angle) + rb * Math.cos(p.angle); }
      pts.push({ u: size / 2 + ((r[0] - r[1]) * f * R3 / 2) * unit, v: size / 2 + ((r[0] + r[1]) * f / 2 - r[2] * f) * unit, w: w, toward: (r[0] + r[1] + r[2]) / R3 });
    }
    for (var m = 0; m < 16; m++) for (var n = m + 1; n < 16; n++) { var d = m ^ n; if ((d & (d - 1)) === 0) { var deep = clamp((1.15 - (pts[m].w + pts[n].w) / 2) / 2.3), facing = clamp(((pts[m].toward + pts[n].toward) / 2 + 1.155) / 2.31); edges.push([m, n, deep * (0.4 + 0.6 * Math.sqrt(facing))]); } }
    edges.sort(function (x, y) { return x[2] - y[2]; });
    ctx.clearRect(0, 0, size, size); ctx.lineWidth = Math.max(1, size / 44); ctx.lineCap = 'round'; ctx.strokeStyle = '#e8e6e1';
    for (var e = 0; e < edges.length; e++) { ctx.globalAlpha = edges[e][2]; ctx.beginPath(); ctx.moveTo(pts[edges[e][0]].u, pts[edges[e][0]].v); ctx.lineTo(pts[edges[e][1]].u, pts[edges[e][1]].v); ctx.stroke(); }
  }
  var frameId = 0;
  function frame(ms) { draw(ms / 1000); frameId = requestAnimationFrame(frame); }
  function show(on) {
    if (frameId) cancelAnimationFrame(frameId);
    frameId = 0;
    if (on && !still) frameId = requestAnimationFrame(frame);
    else draw(0);
  }
  var visible = true;
  function refresh() {
    still = preference.matches;
    show(visible && !document.hidden);
  }
  if (preference.addEventListener) preference.addEventListener('change', refresh);
  document.addEventListener('visibilitychange', refresh);
  if ('IntersectionObserver' in window) {
    new IntersectionObserver(function (entries) {
      visible = entries[0].isIntersecting;
      refresh();
    }).observe(canvas);
  } else refresh();
})();

// The copy buttons read the same text the visitor can inspect.
(function () {
  'use strict';
  const tabs = Array.from(document.querySelectorAll('[role="tab"]'));
  function choose(tab) {
    for (const item of tabs) {
      const selected = tab === item;
      item.setAttribute('aria-selected', String(selected));
      item.tabIndex = selected ? 0 : -1;
      document.getElementById(item.getAttribute('aria-controls')).hidden = !selected;
    }
  }
  tabs.forEach((tab, i) => {
    tab.addEventListener('click', () => choose(tab));
    tab.addEventListener('keydown', e => {
      const positions = { ArrowRight: (i + 1) % tabs.length, ArrowLeft: (i + tabs.length - 1) % tabs.length, Home: 0, End: tabs.length - 1 };
      if (!Object.hasOwn(positions, e.key)) return;
      e.preventDefault();
      const next = tabs[positions[e.key]];
      choose(next);
      next.focus();
    });
  });
  document.querySelector('.tabs').hidden = false;

  document.querySelectorAll('[data-copy-target]').forEach(button => {
    const code = document.getElementById(button.dataset.copyTarget);
    const label = button.querySelector('.do');
    const initial = label.textContent;
    button.hidden = false;
    let reset, copy = 0;
    function say(words, done) {
      clearTimeout(reset);
      label.textContent = words;
      label.classList.toggle('done', done);
      reset = setTimeout(() => {
        label.textContent = initial;
        label.classList.remove('done');
      }, done ? 1900 : 5000);
    }
    button.addEventListener('click', async () => {
      const request = ++copy;
      try {
        await navigator.clipboard.writeText(code.textContent);
        if (request === copy) say('Copied', true);
      } catch {
        if (request !== copy || button.closest('[hidden]')) return;
        const details = code.closest('details');
        if (details) details.open = true;
        const range = document.createRange();
        range.selectNodeContents(code);
        const selection = window.getSelection();
        if (!selection) return say('Select and copy the text', false);
        selection.removeAllRanges();
        selection.addRange(range);
        say('Copy selected text', false);
      }
    });
  });

  // The file never leaves this tab. Reject unexpected sizes before allocating memory.
  if (!window.isSecureContext || !window.crypto?.subtle || !window.File?.prototype.arrayBuffer) return;
  const field = document.getElementById('setup-file');
  const digest = document.getElementById('digest');
  const result = document.getElementById('file-result');
  function message(words, state) {
    result.textContent = words;
    result.dataset.result = state;
  }
  let run = 0;
  field.addEventListener('change', async () => {
    const check = ++run;
    const file = field.files[0];
    if (!file) return message('', '');
    if (file.size !== Number(digest.dataset.bytes)) {
      return message('The file size differs. Do not open this file. Download the installer again.', 'fail');
    }
    message('Checking the SHA-256 on this device…', 'checking');
    try {
      const bytes = new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()));
      if (check !== run) return;
      const hash = Array.from(bytes, b => b.toString(16).padStart(2, '0')).join('');
      if (hash === digest.textContent.trim()) {
        message('SHA-256 matches this release. The installer is unsigned.', 'pass');
      } else {
        message('SHA-256 differs. Do not open this file. Download the installer again.', 'fail');
      }
    } catch {
      if (check === run) message('The file could not be checked here. Use the PowerShell command below.', 'fail');
    }
  });
  document.getElementById('file-check').hidden = false;
})();
