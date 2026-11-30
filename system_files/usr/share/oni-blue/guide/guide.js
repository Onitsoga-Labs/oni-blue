/* Welcome to Oni Blue: the interactive guide.
   Plain script, no network, no modules: it runs from file:// in Helium.
   Shortcuts come from /etc/skel/.config/hypr/dms/binds.lua (the shipped defaults).
   Words come from docs/GUIDE.md. Progress is kept in localStorage only. */
(function () {
  'use strict';

  /* ------------------------------------------------------------------ basics */
  var STORE = 'oni-guide-v1';
  function load() {
    try { return JSON.parse(localStorage.getItem(STORE) || '{}') || {}; } catch (e) { return {}; }
  }
  var S = load();
  S.seen = S.seen || {};
  S.todo = S.todo || {};
  S.quizBest = S.quizBest || 0;
  function save() { try { localStorage.setItem(STORE, JSON.stringify(S)); } catch (e) { /* private mode: fine */ } }

  var mqReduce = window.matchMedia ? matchMedia('(prefers-reduced-motion: reduce)') : { matches: false };
  function calm() { return mqReduce.matches; }
  function $(s, r) { return (r || document).querySelector(s); }
  function $$(s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); }
  function esc(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  function el(tag, cls, html) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (html != null) e.innerHTML = html;
    return e;
  }
  function later(fn, ms) { return setTimeout(fn, calm() ? 0 : ms); }

  /* ------------------------------------------------------------ key chips */
  var LABEL = { Left: '←', Right: '→', Up: '↑', Down: '↓', Space: 'Space', Esc: 'Esc', Del: 'Del', Print: 'Print' };
  function keyLabel(k) {
    if (k === 'Super') return S.path === 'mac' ? '⌘ Super' : 'Super';
    return LABEL[k] || k;
  }
  function splitCombo(c) {
    // "Super+," and "Super+." keep their punctuation key; "+" is only ever a joiner.
    return c.split('+').filter(function (p) { return p !== ''; });
  }
  function comboHTML(c) {
    return '<span class="combo">' + splitCombo(c).map(function (k) {
      return '<kbd>' + esc(keyLabel(k)) + '</kbd>';
    }).join('<span class="plus">+</span>') + '</span>';
  }
  // Text with {Combo} tokens and **bold**.
  function fmt(t) {
    return esc(t)
      .replace(/\{([^}]+)\}/g, function (_, c) { return comboHTML(c.replace(/&#39;/g, "'")); })
      .replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>')
      .replace(/`([^`]+)`/g, '<code>$1</code>');
  }
  function renderCombos(root) {
    $$('[data-combo]', root).forEach(function (n) { n.outerHTML = comboHTML(n.getAttribute('data-combo')).replace('<span class="combo"', '<span class="combo" data-combo="' + esc(n.getAttribute('data-combo')) + '"'); });
    $$('[data-superkey]', root).forEach(function (n) { n.textContent = keyLabel('Super'); });
  }

  /* -------------------------------------------- the shortcuts (binds.lua) */
  // [group, combo, what it does, quiz prompt (optional)]
  var SC = [
    ['Apps', 'Super', 'Open the launcher (tap and release)', 'Open the launcher, like the Start menu'],
    ['Apps', 'Super+Space', 'Open the launcher'],
    ['Apps', 'Super+R', 'Run a command (launcher)'],
    ['Apps', 'Super+E', 'Files', 'Open Files'],
    ['Apps', 'Super+T', 'Terminal (Ghostty)', 'Open a terminal'],
    ['Apps', 'Ctrl+Alt+T', 'Terminal (Ghostty)'],
    ['Apps', 'Super+B', 'Browser profile picker', 'Choose a browser profile'],
    ['System', 'Super+I', 'Settings', 'Open Settings'],
    ['System', 'Super+,', 'Settings'],
    ['System', 'Super+A', 'Quick settings', 'Open quick settings'],
    ['System', 'Super+N', 'Notifications', 'Show your notifications'],
    ['System', 'Super+V', 'Clipboard history', 'Open the clipboard history'],
    ['System', 'Super+.', 'Emoji', 'Type an emoji'],
    ['System', 'Super+L', 'Lock', 'Lock the screen'],
    ['System', 'Super+X', 'Power menu', 'Open the power menu'],
    ['System', 'Super+P', 'Display mode (next profile)'],
    ['System', 'Super+W', 'Wallpaper picker', 'Change the wallpaper'],
    ['System', 'Super+Y', 'Wallpaper picker'],
    ['System', 'Super+Shift+W', 'Next wallpaper (random)', 'Switch to another wallpaper'],
    ['System', 'Super+/', 'Show every keyboard shortcut', 'Show every keyboard shortcut'],
    ['System', 'Ctrl+Shift+Esc', 'Task manager (system monitor)', 'Open the task manager'],
    ['System', 'Ctrl+Alt+Del', 'Lock, log out or power'],
    ['Screenshots', 'Super+Shift+S', 'Screenshot of an area', 'Take a screenshot of an area'],
    ['Screenshots', 'Print', 'Screenshot of an area'],
    ['Screenshots', 'Ctrl+Print', 'Screenshot of the whole screen'],
    ['Screenshots', 'Alt+Print', 'Screenshot of a window'],
    ['Screenshots', 'Super+Shift+C', 'Color picker', 'Pick a color from the screen'],
    ['Windows', 'Super+Q', 'Close window (terminals ask first)', 'Close a window'],
    ['Windows', 'Alt+F4', 'Close window (terminals ask first)'],
    ['Windows', 'Alt+Tab', 'Next window', 'Switch to the next window'],
    ['Windows', 'Alt+Shift+Tab', 'Previous window'],
    ['Windows', 'Super+Left', 'Snap window left', 'Snap a window to the left'],
    ['Windows', 'Super+Right', 'Snap window right'],
    ['Windows', 'Super+Up', 'Maximize', 'Maximize a window'],
    ['Windows', 'Super+Down', 'Restore'],
    ['Windows', 'Super+F', 'Fullscreen', 'Make a window fullscreen'],
    ['Windows', 'Super+Shift+F', 'Float window (press again to tile it)', 'Make a window float'],
    ['Windows', 'Super+J', 'Flip the split direction', 'Flip a split from side-by-side to top-and-bottom'],
    ['Windows', 'Super+Shift+Left', 'Move window to the left monitor'],
    ['Windows', 'Super+Shift+Right', 'Move window to the right monitor'],
    ['Desktops', 'Super+D', 'Show desktop', 'Show the desktop'],
    ['Desktops', 'Super+M', 'Show desktop'],
    ['Desktops', 'Super+Tab', 'Overview of windows and desktops', 'See every window and desktop at once'],
    ['Desktops', 'Super+Ctrl+Left', 'Previous desktop'],
    ['Desktops', 'Super+Ctrl+Right', 'Next desktop', 'Go to the next desktop'],
    ['Desktops', 'Super+Ctrl+D', 'New desktop', 'Open a new, empty desktop']
  ];
  for (var di = 1; di <= 10; di++) {
    var dk = di === 10 ? '0' : String(di);
    SC.push(['Desktops', 'Super+' + dk, 'Go to desktop ' + di, di === 3 ? 'Go to desktop 3' : null, true]);
    SC.push(['Desktops', 'Super+Shift+' + dk, 'Move the window to desktop ' + di, di === 2 ? 'Move the window to desktop 2' : null, true]);
  }
  // App shortcuts the guide mentions (inside apps, not the desktop's).
  var APPKEYS = {
    'Ctrl+C': 'Copy (inside apps, as on Windows)',
    'Ctrl+V': 'Paste (inside apps, as on Windows)',
    'Ctrl+Z': 'Undo (inside apps)',
    'Ctrl+S': 'Save (inside apps)',
    'Ctrl+Shift+C': 'Copy, in a terminal',
    'Ctrl+Shift+V': 'Paste, in a terminal'
  };
  var MODS = ['Ctrl', 'Alt', 'Shift', 'Super'];
  function canon(mods, key) {
    var parts = MODS.filter(function (m) { return mods.indexOf(m) >= 0; });
    if (key) parts.push(key);
    return parts.join('+');
  }
  function canonStr(c) {
    var ps = splitCombo(c);
    var mods = ps.filter(function (p) { return MODS.indexOf(p) >= 0; });
    var key = ps.filter(function (p) { return MODS.indexOf(p) < 0; })[0] || null;
    return canon(mods, key);
  }
  var BYCOMBO = {};
  SC.forEach(function (s) { BYCOMBO[canonStr(s[1])] = { act: s[2], sys: true, combo: s[1] }; });
  Object.keys(APPKEYS).forEach(function (c) { BYCOMBO[canonStr(c)] = { act: APPKEYS[c], sys: false, combo: c }; });

  /* ------------------------------------------------------------ chapters */
  var ORDER = {
    none: ['quick', 'pieces', 'keys', 'tiling', 'dms', 'titlebars', 'colors', 'workspaces', 'browser', 'battery', 'safe', 'apps', 'from', 'help', 'firsts'],
    windows: ['quick', 'from', 'keys', 'tiling', 'workspaces', 'browser', 'dms', 'battery', 'apps', 'safe', 'colors', 'titlebars', 'pieces', 'help', 'firsts'],
    mac: ['quick', 'from', 'keys', 'tiling', 'workspaces', 'dms', 'browser', 'battery', 'apps', 'safe', 'colors', 'titlebars', 'pieces', 'help', 'firsts'],
    linux: ['quick', 'pieces', 'from', 'safe', 'tiling', 'keys', 'dms', 'workspaces', 'browser', 'battery', 'colors', 'titlebars', 'apps', 'help', 'firsts'],
    'new': ['quick', 'pieces', 'keys', 'tiling', 'workspaces', 'dms', 'colors', 'browser', 'battery', 'safe', 'apps', 'titlebars', 'help', 'firsts', 'from']
  };
  var REDRAW = []; // things that print key names, redrawn when the path changes (⌘ for Mac)
  var PATHNAME = { windows: 'Windows', mac: 'a Mac', linux: 'another Linux', 'new': 'a fresh start' };
  var chapters = $('#chapters');
  $$('.ch .eyebrow').forEach(function (e) { e.setAttribute('data-base', e.textContent); });

  function applyOrder() {
    var order = ORDER[S.path] || ORDER.none;
    order.forEach(function (id, i) {
      var sec = document.getElementById(id);
      chapters.appendChild(sec);
      var eb = $('.eyebrow', sec);
      eb.textContent = (i < 9 ? '0' : '') + (i + 1) + ' · ' + eb.getAttribute('data-base');
    });
    buildNav(order);
  }

  var navdots = $('#navdots');
  function buildNav(order) {
    navdots.innerHTML = '';
    order.forEach(function (id, i) {
      var sec = document.getElementById(id);
      var a = el('a', S.seen[id] ? 'seen' : '', '<span class="tip">' + esc(sec.getAttribute('data-title')) + '</span>');
      a.href = '#' + id;
      a.setAttribute('aria-label', (i + 1) + '. ' + sec.getAttribute('data-title'));
      a.dataset.id = id;
      navdots.appendChild(a);
    });
  }

  function setPath(p, jump) {
    S.path = p; save();
    $$('#paths .path').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.path === p)); });
    applyOrder();
    renderCombos(document);
    var pb = $('#pathbtn');
    pb.hidden = false;
    $('#pathlabel').textContent = 'From ' + PATHNAME[p];
    pb.setAttribute('aria-label', 'Coming from ' + PATHNAME[p] + '. Change');
    if (p !== 'new') FROM.show(p);
    REDRAW.forEach(function (f) { f(); });
    if (jump) {
      var first = chapters.firstElementChild;
      later(function () { first.scrollIntoView({ behavior: calm() ? 'auto' : 'smooth', block: 'start' }); }, 250);
    }
  }

  /* --------------------------------------------------------------- hero */
  function initHero() {
    // Stars: a fixed pattern so the sky looks the same every visit.
    var sky = $('#sky'), seed = 7;
    function rnd() { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }
    for (var i = 0; i < 90; i++) {
      var s = el('i');
      var big = rnd() > 0.9;
      s.style.cssText = 'left:' + (rnd() * 100).toFixed(2) + '%;top:' + (rnd() * 100).toFixed(2) + '%;--s:' + (big ? 3 : 1.5 + rnd()).toFixed(1) + 'px;--o:' + (0.25 + rnd() * 0.6).toFixed(2) + ';--d:' + (3 + rnd() * 5).toFixed(1) + 's;--delay:-' + (rnd() * 6).toFixed(1) + 's';
      sky.appendChild(s);
    }
    // The hover flick from BRAND.md: a quick 120° turn with a small overshoot.
    $$('.mark').forEach(function (m) {
      var f = $('.flick', m);
      if (!f) return;
      var turns = 0;
      var host = m.closest('button, a') || m;
      function flick() { turns++; f.style.transform = 'rotate(' + turns * 120 + 'deg)'; }
      host.addEventListener('mouseenter', flick);
      host.addEventListener('click', flick);
    });
    $$('#paths .path').forEach(function (b) {
      b.addEventListener('click', function () { setPath(b.dataset.path, true); });
    });
    $('#pathbtn').addEventListener('click', function () {
      $('#hero').scrollIntoView({ behavior: calm() ? 'auto' : 'smooth' });
      later(function () { var b = $('#paths .path[aria-pressed="true"]') || $('#paths .path'); b.focus({ preventScroll: true }); }, 500);
    });
    $('#themebtn').addEventListener('click', function () {
      var t = document.documentElement.getAttribute('data-theme') === 'light' ? 'dark' : 'light';
      document.documentElement.setAttribute('data-theme', t);
      S.theme = t; save();
    });
    var tb = $('.topbar');
    window.addEventListener('scroll', function () { tb.classList.toggle('scrolled', window.scrollY > 10); }, { passive: true });
  }

  /* -------------------------------------------------- watching the scroll */
  function initObservers() {
    if (!('IntersectionObserver' in window)) {
      $$('.reveal').forEach(function (r) { r.classList.add('in'); });
      return;
    }
    var rio = new IntersectionObserver(function (es) {
      es.forEach(function (e) {
        if (e.isIntersecting) { e.target.classList.add('in'); rio.unobserve(e.target); }
      });
    }, { threshold: 0.15 });
    $$('.reveal').forEach(function (r, i) { r.style.transitionDelay = (i % 5) * 70 + 'ms'; rio.observe(r); });

    var cio = new IntersectionObserver(function (es) {
      es.forEach(function (e) {
        var id = e.target.id;
        if (e.isIntersecting) {
          if (!S.seen[id]) { S.seen[id] = 1; save(); }
          $$('#navdots a').forEach(function (a) {
            if (a.dataset.id === id) { a.classList.add('here', 'seen'); a.setAttribute('aria-current', 'true'); }
            else { a.classList.remove('here'); a.removeAttribute('aria-current'); }
          });
        }
        if (id === 'colors') COLORS.visible(e.isIntersecting);
      });
    }, { rootMargin: '-45% 0px -45% 0px' });
    $$('.ch').forEach(function (c) { cio.observe(c); });
  }

  function tickClocks() {
    var d = new Date();
    var t = String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
    $$('[data-clock]').forEach(function (c) { c.textContent = t; });
  }

  /* ---------------------------------------------------- shared mini desk */
  var APPS = {
    term: { name: 'Terminal', color: '#8E9DBF', body: 'term', quit: true },
    files: { name: 'Files', color: '#E4EEFF', body: 'grid' },
    helium: { name: 'Helium', color: '#4F8DF5', body: 'lines' },
    editor: { name: 'Text Editor', color: '#F3ECE0', body: 'lines' },
    calc: { name: 'Calculator', color: '#2B5FD0', body: 'grid' },
    bazaar: { name: 'Bazaar', color: '#4F8DF5', body: 'grid' },
    video: { name: 'Celluloid', color: '#8E9DBF', body: 'lines' },
    dialog: { name: 'Save changes?', color: '#4F8DF5', body: 'dialog' }
  };
  function bodyHTML(kind) {
    if (kind === 'term') return '<div class="wbody term"><p><span>❯</span> ls</p><p>Documents  Pictures</p><p><span>❯</span> ▌</p></div>';
    if (kind === 'grid') return '<div class="wbody grid"><i></i><i></i><i></i><i></i><i></i><i></i></div>';
    if (kind === 'dialog') return '<div class="wbody" style="gap:1cqi"><i></i><i style="width:60%"></i><span class="dlg-ok" style="justify-self:end;padding:.4cqi 1.2cqi;border-radius:1cqi;background:#4F8DF5;color:#0A1020;font:700 clamp(6px,1.2cqi,11px) var(--font)">OK</span></div>';
    return '<div class="wbody"><i></i><i></i><i></i><i></i></div>';
  }
  function winEl(app) {
    var a = APPS[app];
    var w = el('div', 'win', '<div class="wi"><div class="wtitle"><span class="ai" style="--app:' + a.color + '"></span>' + esc(a.name) + '</div>' + bodyHTML(a.body) + '</div>');
    return w;
  }
  // Tiling area inside the mini desktop, in % of the desk (bar on top, dock below).
  var AREA = { x: 0.6, y: 8, w: 98.8, h: 81 };
  var FULL = { x: 0, y: 0, w: 100, h: 100 };
  var ASPECT = 1.6;
  function place(e, r) {
    e.style.left = r.x + '%'; e.style.top = r.y + '%';
    e.style.width = r.w + '%'; e.style.height = r.h + '%';
  }
  // Dwindle layout: each split halves its box, side by side when the box is wide.
  function layout(node, r, out) {
    if (!node) return out;
    if (node.leaf != null) { out[node.leaf] = r; return out; }
    var k = node.ratio || 0.5;
    if (out.splits) out.splits.push({ node: node, r: r });
    if (node.dir === 'h') {
      layout(node.a, { x: r.x, y: r.y, w: r.w * k, h: r.h }, out);
      layout(node.b, { x: r.x + r.w * k, y: r.y, w: r.w * (1 - k), h: r.h }, out);
    } else {
      layout(node.a, { x: r.x, y: r.y, w: r.w, h: r.h * k }, out);
      layout(node.b, { x: r.x, y: r.y + r.h * k, w: r.w, h: r.h * (1 - k) }, out);
    }
    return out;
  }
  function splitDir(r) { return r.w * ASPECT >= r.h ? 'h' : 'v'; }
  function insertLeaf(tree, target, id) {
    if (!tree) return { leaf: id };
    var rects = layout(tree, AREA, {});
    if (target == null || !rects[target]) {
      var ids = Object.keys(rects); target = Number(ids[ids.length - 1]);
    }
    var dir = splitDir(rects[target]);
    return (function rep(n) {
      if (n.leaf != null) return n.leaf === target ? { dir: dir, a: n, b: { leaf: id } } : n;
      return { dir: n.dir, ratio: n.ratio, a: rep(n.a), b: rep(n.b) };
    })(tree);
  }
  // A window dropped on another (Hyprland dwindle, precise_mouse_move): it takes the
  // side of that window nearest the pointer, l r t or b
  function insertAt(tree, target, id, side) {
    var dir = side === 'l' || side === 'r' ? 'h' : 'v', first = side === 'l' || side === 't';
    return (function rep(n) {
      if (n.leaf != null) return n.leaf === target ? { dir: dir, a: first ? { leaf: id } : n, b: first ? n : { leaf: id } } : n;
      return { dir: n.dir, ratio: n.ratio, a: rep(n.a), b: rep(n.b) };
    })(tree);
  }
  function removeLeaf(n, id) {
    if (!n) return null;
    if (n.leaf != null) return n.leaf === id ? null : n;
    var a = removeLeaf(n.a, id), b = removeLeaf(n.b, id);
    if (!a) return b;
    if (!b) return a;
    return { dir: n.dir, ratio: n.ratio, a: a, b: b };
  }
  function parentOf(n, id) {
    if (!n || n.leaf != null) return null;
    if ((n.a.leaf === id) || (n.b.leaf === id)) return n;
    return parentOf(n.a, id) || parentOf(n.b, id);
  }
  function swapLeaves(n, a, b) {
    if (!n) return;
    if (n.leaf != null) { if (n.leaf === a) n.leaf = b; else if (n.leaf === b) n.leaf = a; return; }
    swapLeaves(n.a, a, b); swapLeaves(n.b, a, b);
  }
  function countLeaves(n) { return !n ? 0 : n.leaf != null ? 1 : countLeaves(n.a) + countLeaves(n.b); }

  /* --------------------------------------------------------- tiling demo */
  var TILE = (function () {
    var desk = $('#tdesk'), area = $('#tarea'), live = $('#tlive'), launcher = $('#tlauncher');
    var tree = null, wins = {}, focus = null, maxed = null, full = null, nid = 1, floats = 0;

    function say(h) { live.innerHTML = h; }
    function all() { return Object.keys(wins).map(Number); }
    function tiled() { return all().filter(function (i) { return !wins[i].floating; }); }

    var gutters = [];
    function drawGutters() {
      gutters.forEach(function (g) { g.remove(); });
      gutters = [];
      if (maxed != null || full != null) return;
      var res = layout(tree, AREA, { splits: [] });
      res.splits.forEach(function (sp) {
        var n = sp.node, r = sp.r, k = n.ratio || 0.5, g = el('div', 'gutter ' + n.dir);
        if (n.dir === 'h') place(g, { x: r.x + r.w * k, y: r.y, w: 0, h: r.h });
        else place(g, { x: r.x, y: r.y + r.h * k, w: r.w, h: 0 });
        if (n.dir === 'h') g.style.width = ''; else g.style.height = '';
        g.title = 'Drag to resize';
        g.addEventListener('pointerdown', function (ev) {
          ev.preventDefault(); ev.stopPropagation();
          var box = desk.getBoundingClientRect();
          desk.classList.add('resizing'); g.classList.add('drag');
          function mv(m) {
            var v = n.dir === 'h' ? ((m.clientX - box.left) / box.width * 100 - r.x) / r.w : ((m.clientY - box.top) / box.height * 100 - r.y) / r.h;
            n.ratio = Math.max(0.2, Math.min(0.8, v));
            render();
          }
          function up() {
            desk.classList.remove('resizing');
            window.removeEventListener('pointermove', mv); window.removeEventListener('pointerup', up);
            say('Resized. On your desktop, drag any edge between windows the same way.');
          }
          window.addEventListener('pointermove', mv); window.addEventListener('pointerup', up);
        });
        area.appendChild(g);
        gutters.push(g);
      });
    }
    var wispEl = $('#twisp'), wispT = [];
    function wisp(app, combo) {
      wispT.forEach(clearTimeout); wispT = [];
      $('.wtxt', wispEl).textContent = 'Opening ' + APPS[app].name;
      $('.wkeys', wispEl).innerHTML = splitCombo(combo).map(function (k) { return '<kbd>' + esc(keyLabel(k)) + '</kbd>'; }).join('');
      wispEl.classList.add('show');
      wispT.push(setTimeout(function () { wispEl.classList.remove('show'); }, calm() ? 700 : 900));
    }
    function render() {
      var rects = layout(tree, AREA, {});
      all().forEach(function (id) {
        var w = wins[id], r;
        if (full === id) r = FULL;
        else if (maxed === id) r = AREA;
        else if (w.floating) r = w.frect;
        else if (w.lifted) r = w.lifted;
        else r = rects[id];
        if (r) place(w.el, r);
        w.el.classList.toggle('focus', focus === id);
        w.el.classList.toggle('float', !!w.floating);
        w.el.classList.toggle('max', maxed === id);
        w.el.classList.toggle('fullscreen', full === id);
      });
      desk.classList.toggle('full', full != null);
      drawGutters();
    }
    function setFocus(id) { focus = id; render(); }

    function open(app) {
      closeLauncher();
      if (all().length >= 6) { say('Six windows is plenty for a screen this small. Close one with ' + comboHTML('Super+Q') + '.'); return; }
      var id = nid++;
      var w = { app: app, el: winEl(app), floating: false };
      wins[id] = w;
      w.el.dataset.id = id;
      if (app !== 'dialog') addBarButtons(w.el, id);
      w.el.classList.add('enter');
      area.appendChild(w.el);
      if (app === 'dialog') {
        w.floating = true;
        w.frect = { x: 33, y: 33, w: 34, h: 30 };
        var ok = $('.dlg-ok', w.el);
        ok.addEventListener('click', function (ev) { ev.stopPropagation(); close(id, true); });
      } else {
        var target = (focus != null && wins[focus] && !wins[focus].floating) ? focus : null;
        tree = insertLeaf(tree, target, id);
      }
      maxed = null; full = null; focus = id;
      // Start where it will land, then fade in.
      var rects = layout(tree, AREA, {});
      place(w.el, w.floating ? w.frect : rects[id]);
      requestAnimationFrame(function () { requestAnimationFrame(function () { w.el.classList.remove('enter'); }); });
      wire(w.el, id);
      render();
      if (app === 'dialog') { say('Dialogs and small pop-ups <b>float on their own</b>. Click OK to close it.'); return; }
      var n = tiled().length;
      if (n === 1) say('One window fills the screen.');
      else if (n === 2) say('<b>Two windows:</b> the screen splits in two.');
      else say('<b>' + n + ' windows:</b> the newest one split the window you were in. Nothing hides behind anything.');
    }

    function close(id, force) {
      if (id == null || !wins[id]) { say('Nothing to close. Open something first.'); return; }
      var w = wins[id];
      if (APPS[w.app].quit && !w.asking && !force) {
        w.asking = true;
        var q = el('div', 'quit', '<div>Quit?<small>Press Super+Q again to quit</small></div>');
        $('.wi', w.el).appendChild(q);
        q.addEventListener('click', function (ev) { ev.stopPropagation(); close(id, true); });
        say('Terminals ask first, so you never lose work by accident. Press ' + comboHTML('Super+Q') + ' again to quit.');
        return;
      }
      tree = removeLeaf(tree, id);
      delete wins[id];
      if (maxed === id) maxed = null;
      if (full === id) full = null;
      w.el.classList.add('leave');
      setTimeout(function () { w.el.remove(); }, calm() ? 0 : 380);
      var rest = all();
      focus = rest.length ? rest[rest.length - 1] : null;
      render();
      var n = tiled().length;
      say(n ? 'Closed. The others grow to fill the space.' : 'Empty desktop. Open something with ' + comboHTML('Super+T') + ' or the launcher.');
    }

    function cancelQuit() {
      all().forEach(function (id) {
        var w = wins[id];
        if (w.asking) { w.asking = false; var q = $('.quit', w.el); if (q) q.remove(); }
      });
    }

    function flip() {
      var p = parentOf(tree, focus);
      if (!p) { say('Flip needs two windows side by side or stacked. Open another one.'); return; }
      p.dir = p.dir === 'h' ? 'v' : 'h';
      render();
      say(p.dir === 'v' ? 'Flipped: <b>side-by-side</b> became <b>top-and-bottom</b>.' : 'Flipped: <b>top-and-bottom</b> became <b>side-by-side</b>.');
    }

    function float() {
      var w = wins[focus];
      if (!w) { say('Click a window first.'); return; }
      if (w.app === 'dialog') { say('Dialogs already float.'); return; }
      if (w.floating) {
        w.floating = false;
        var t = tiled().filter(function (i) { return i !== focus; });
        tree = insertLeaf(tree, t.length ? t[t.length - 1] : null, focus);
        say('Back in the tiles.');
      } else {
        tree = removeLeaf(tree, focus);
        w.floating = true;
        floats = (floats + 1) % 4;
        w.frect = { x: 22 + floats * 4, y: 20 + floats * 4, w: 50, h: 54 };
        say('<b>Floating.</b> Drag it around by its title bar. Press ' + comboHTML('Super+Shift+F') + ' again to tile it.');
      }
      if (maxed === focus) maxed = null;
      render();
    }

    function snap(dir) {
      var w = wins[focus];
      if (!w || w.floating) { say('Snapping works on tiled windows. Click one first.'); return; }
      var rects = layout(tree, AREA, {}), me = rects[focus], best = null, bestEdge = dir === 'l' ? -1 : 999;
      Object.keys(rects).forEach(function (k) {
        var id = Number(k), r = rects[id];
        if (id === focus) return;
        var overlapY = r.y < me.y + me.h - 0.1 && r.y + r.h > me.y + 0.1;
        if (!overlapY) return;
        if (dir === 'l' && r.x + r.w <= me.x + 0.1 && r.x + r.w > bestEdge) { best = id; bestEdge = r.x + r.w; }
        if (dir === 'r' && r.x >= me.x + me.w - 0.1 && r.x < bestEdge) { best = id; bestEdge = r.x; }
      });
      if (best == null) { say('It\'s already as far ' + (dir === 'l' ? 'left' : 'right') + ' as it goes.'); return; }
      swapLeaves(tree, focus, best);
      render();
      say('Snapped ' + (dir === 'l' ? 'left' : 'right') + ': it traded places with its neighbor.');
    }

    function maximize(on) {
      if (focus == null) { say('Click a window first.'); return; }
      maxed = on ? focus : null;
      render();
      say(on ? '<b>Maximized.</b> The bar stays. ' + comboHTML('Super+Down') + ' restores it.' : 'Restored to its tile.');
    }
    function fullscreen() {
      if (focus == null) { say('Click a window first.'); return; }
      full = full === focus ? null : focus;
      render();
      say(full != null ? '<b>Fullscreen:</b> even the bar steps aside. Press ' + comboHTML('Super+F') + ' again to come back.' : 'Out of fullscreen.');
    }

    function openLauncher() {
      launcher.classList.add('open');
      var b = $('.apps button', launcher);
      if (b) b.focus({ preventScroll: true });
      say('The launcher. Tap ' + comboHTML('Super') + ' on your desktop to get the real one. Pick an app.');
    }
    function closeLauncher() { launcher.classList.remove('open'); }

    // Oni Blue's title bar buttons (hyprbars): maximize, then close at the far right.
    // Their glyphs show while the pointer is on the bar.
    function addBarButtons(e, id) {
      var b = el('span', 'tbtns', '<button type="button" class="tbtn max" tabindex="-1" aria-label="Maximize">+</button><button type="button" class="tbtn cls" tabindex="-1" aria-label="Close">×</button>');
      $('.wtitle', e).appendChild(b);
      $('.max', b).addEventListener('click', function (ev) { ev.stopPropagation(); focus = id; maximize(maxed !== id); });
      // A plain close, as on your desktop (only Super+Q makes terminals ask first)
      $('.cls', b).addEventListener('click', function (ev) { ev.stopPropagation(); focus = id; close(id, true); });
    }

    // Drag by the title bar, as on your desktop. A floating window just moves. A tiled
    // one lifts out of its tile (the others close the gap) and, dropped on another
    // window, takes the side of it nearest the pointer (left, right, top or bottom).
    var SIDE = { l: 'left', r: 'right', t: 'top', b: 'bottom' };
    function sideOf(r, px, py) {
      var rx = (px - r.x) / r.w, ry = (py - r.y) / r.h;
      if (ry < rx && ry < 1 - rx) return 't';
      if (ry > rx && ry > 1 - rx) return 'b';
      return rx < 0.5 ? 'l' : 'r';
    }
    function halfOf(r, s) {
      if (s === 'l') return { x: r.x, y: r.y, w: r.w / 2, h: r.h };
      if (s === 'r') return { x: r.x + r.w / 2, y: r.y, w: r.w / 2, h: r.h };
      if (s === 't') return { x: r.x, y: r.y, w: r.w, h: r.h / 2 };
      return { x: r.x, y: r.y + r.h / 2, w: r.w, h: r.h / 2 };
    }
    function track(mv, up) {
      function end(ev) {
        window.removeEventListener('pointermove', mv);
        window.removeEventListener('pointerup', end);
        window.removeEventListener('pointercancel', end);
        up(ev);
      }
      window.addEventListener('pointermove', mv);
      window.addEventListener('pointerup', end);
      window.addEventListener('pointercancel', end);
    }
    function dragFloating(e, w, ev) {
      var rect = desk.getBoundingClientRect(), sx = ev.clientX, sy = ev.clientY, fx = w.frect.x, fy = w.frect.y;
      e.classList.add('dragging');
      track(function (m) {
        w.frect.x = Math.max(-10, Math.min(80, fx + (m.clientX - sx) / rect.width * 100));
        w.frect.y = Math.max(0, Math.min(80, fy + (m.clientY - sy) / rect.height * 100));
        place(e, w.frect);
      }, function () { e.classList.remove('dragging'); });
    }
    function dragTiled(e, id, ev) {
      var w = wins[id], rect = desk.getBoundingClientRect(), sx = ev.clientX, sy = ev.clientY;
      var before = JSON.parse(JSON.stringify(tree)), r0 = layout(tree, AREA, {})[id];
      if (!r0) return;
      var gx = (sx - rect.left) / rect.width * 100 - r0.x, gy = (sy - rect.top) / rect.height * 100 - r0.y;
      var started = false, drop = null, hint = null;
      track(function (m) {
        if (!started) {
          if (Math.abs(m.clientX - sx) + Math.abs(m.clientY - sy) < 6) return;   // a click, not a drag
          started = true;
          tree = removeLeaf(tree, id);
          w.lifted = { x: r0.x, y: r0.y, w: r0.w, h: r0.h };
          e.classList.add('dragging', 'lifted');
          hint = el('div', 'drophint');
          area.appendChild(hint);
          render();
        }
        var px = (m.clientX - rect.left) / rect.width * 100, py = (m.clientY - rect.top) / rect.height * 100;
        w.lifted.x = px - gx; w.lifted.y = py - gy;
        place(e, w.lifted);
        var rects = layout(tree, AREA, {});
        drop = null;
        Object.keys(rects).forEach(function (k) {
          var r = rects[k];
          if (px >= r.x && px <= r.x + r.w && py >= r.y && py <= r.y + r.h) drop = { id: Number(k), side: sideOf(r, px, py), r: r };
        });
        if (drop) { place(hint, halfOf(drop.r, drop.side)); hint.classList.add('show'); }
        else hint.classList.remove('show');
      }, function () {
        if (!started) return;
        if (hint) hint.remove();
        e.classList.remove('dragging', 'lifted');
        delete w.lifted;
        if (drop && wins[drop.id]) {
          tree = insertAt(tree, drop.id, id, drop.side);
          say('Moved: it took the <b>' + SIDE[drop.side] + '</b> side of ' + esc(APPS[wins[drop.id].app].name) + '. Drop it near another edge to pick a different side.');
        } else if (!tree) {
          tree = { leaf: id };
          say('With one window there\'s nowhere else to go. Open another one, then drag again.');
        } else {
          tree = before;
          say('Dropped on no window, so it went back. Drop it on another window to move it there.');
        }
        focus = id;
        render();
      });
    }

    function wire(e, id) {
      e.addEventListener('pointerdown', function () {
        if (launcher.classList.contains('open')) closeLauncher();
        if (focus !== id) setFocus(id);
      });
      $('.wtitle', e).addEventListener('pointerdown', function (ev) {
        if (ev.button !== 0 || ev.target.closest('.tbtn')) return;
        var w = wins[id];
        if (!w || full === id) return;
        ev.preventDefault();
        if (maxed === id) { say('A maximized window stays put. Click its <b>+</b> again, or press ' + comboHTML('Super+Down') + ', to put it back in its tile.'); return; }
        if (w.floating) dragFloating(e, w, ev); else dragTiled(e, id, ev);
      });
    }

    // Launcher apps
    var la = $('.apps', launcher);
    ['term', 'files', 'helium', 'editor', 'calc', 'bazaar'].forEach(function (k) {
      var b = el('button', '', '<i style="--app:' + APPS[k].color + '"></i>' + esc(APPS[k].name));
      b.type = 'button';
      b.addEventListener('click', function () { open(k); desk.focus({ preventScroll: true }); });
      la.appendChild(b);
    });
    $('#tdock').addEventListener('click', function () { launcher.classList.contains('open') ? closeLauncher() : openLauncher(); });

    var CTL = [
      ['Super', 'Launcher', function () { launcher.classList.contains('open') ? closeLauncher() : openLauncher(); }],
      ['Super+T', 'Terminal', function () { wisp('term', 'Super+T'); later(function () { open('term'); }, 350); }],
      ['Super+E', 'Files', function () { wisp('files', 'Super+E'); later(function () { open('files'); }, 350); }],
      ['Super+Q', 'Close', function () { close(focus); }],
      ['Super+J', 'Flip split', flip],
      ['Super+Shift+F', 'Float', float],
      ['Super+Left', 'Snap left', function () { snap('l'); }],
      ['Super+Right', 'Snap right', function () { snap('r'); }],
      ['Super+Up', 'Maximize', function () { maximize(true); }],
      ['Super+Down', 'Restore', function () { maximize(false); }],
      ['Super+F', 'Fullscreen', fullscreen],
      [null, 'Open a dialog', function () { open('dialog'); }],
      [null, 'Start over', reset]
    ];
    var ctl = $('#tctl');
    function drawCtl() {
      ctl.innerHTML = '';
      CTL.forEach(function (c) {
        var b = el('button', 'ctl', (c[0] ? comboHTML(c[0]) : '') + '<span>' + esc(c[1]) + '</span>');
        b.type = 'button';
        b.addEventListener('click', function () { cancelQuitUnless(c[0]); c[2](); });
        ctl.appendChild(b);
      });
    }
    function cancelQuitUnless(c) { if (c !== 'Super+Q') cancelQuit(); }

    desk.addEventListener('keydown', function (e) {
      if (e.target !== desk && !launcher.contains(e.target)) return;
      var k = e.key.toLowerCase(), handled = true;
      if (e.key === 'Escape') { closeLauncher(); cancelQuit(); desk.focus({ preventScroll: true }); }
      else if (launcher.contains(e.target)) { handled = false; }
      else if (k === 't') { wisp('term', 'Super+T'); later(function () { open('term'); }, 350); }
      else if (k === 'e') { wisp('files', 'Super+E'); later(function () { open('files'); }, 350); }
      else if (k === 'q') close(focus);
      else if (k === 'j') flip();
      else if (k === 'f' && e.shiftKey) float();
      else if (k === 'f') fullscreen();
      else if (k === 'd') open('dialog');
      else if (e.key === 'ArrowLeft') snap('l');
      else if (e.key === 'ArrowRight') snap('r');
      else if (e.key === 'ArrowUp') maximize(true);
      else if (e.key === 'ArrowDown') maximize(false);
      else if (e.key === ' ' || e.key === 'Enter' || k === 'meta' || k === 'os') openLauncher();
      else handled = false;
      if (handled) { e.preventDefault(); if (k !== 'q') cancelQuit(); }
    });

    function reset() {
      all().forEach(function (id) { wins[id].el.remove(); });
      wins = {}; tree = null; focus = null; maxed = null; full = null;
      closeLauncher();
      open('helium');
      say('One window fills the screen. Open a second one, then drag one by its title bar.');
    }

    REDRAW.push(drawCtl);
    return { init: function () { drawCtl(); reset(); } };
  })();

  /* ---------------------------------------------------------- the pieces */
  var PIECES = [
    { id: 'oni', name: 'Oni Blue', sub: 'The whole thing', what: 'The whole operating system: everything below, set up to work together.', like: 'Windows or macOS as a whole' },
    { id: 'fedora', name: 'Fedora Silverblue', sub: 'The foundation', what: 'The Linux system underneath: the drivers and the core programs. Oni Blue is built on it.', like: 'The part of Windows you never see' },
    { id: 'hyprland', name: 'Hyprland', sub: 'The tiling window manager', what: 'It draws your windows, tiles them as you open them and animates them. Drag an edge to resize. It also runs your desktops: Super+1 to Super+0, and Super+Tab for the overview.', like: 'The part of Windows that moves and snaps windows' },
    { id: 'dms', name: 'DMS (Dux Modular Shell)', sub: 'Everything around your windows', what: 'The bar, launcher, dock, notifications, control center, lock screen, settings and wallpaper picker. Plugins add more.', like: 'The taskbar, Start menu, Action Center and lock screen together' },
    { id: 'gnome', name: 'GNOME', sub: 'The spare desktop', what: 'A second, more traditional desktop, kept as a backup. Pick it at the login screen.', like: 'A spare desktop for when you want something familiar' }
  ];
  function initPieces() {
    var stage = $('#stage'), list = $('#layers'), info = $('#layerinfo');
    function pick(id) {
      var p = PIECES.filter(function (x) { return x.id === id; })[0];
      stage.setAttribute('data-sel', id);
      $$('.layer', list).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.id === id)); });
      info.innerHTML = '<h3>' + esc(p.name) + '</h3><p>' + esc(p.what) + '</p><p class="like"><span>Like…</span> ' + esc(p.like) + '</p>';
    }
    PIECES.forEach(function (p) {
      var b = el('button', 'layer', '<span class="dot" aria-hidden="true"></span><span><b>' + esc(p.name) + '</b><br><small>' + esc(p.sub) + '</small></span><span aria-hidden="true">→</span>');
      b.type = 'button'; b.dataset.id = p.id;
      b.addEventListener('click', function () { pick(p.id); });
      b.addEventListener('mouseenter', function () { pick(p.id); });
      b.addEventListener('focus', function () { pick(p.id); });
      list.appendChild(b);
    });
    var ab = $('#apartbtn');
    ab.addEventListener('click', function () {
      var on = !stage.classList.contains('apart');
      stage.classList.toggle('apart', on);
      ab.setAttribute('aria-pressed', String(on));
      ab.classList.toggle('on', on);
      ab.textContent = on ? 'Put it back together' : 'Take it apart';
    });
    ab.textContent = 'Put it back together';
    pick('oni');
  }

  /* --------------------------------------------------------- coming from */
  var FROMDATA = {
    windows: {
      lede: 'Most Windows keys work here too. Search for the thing you reach for.',
      rows: [
        ['Start menu', 'Press and release {Super}, or click the Oni Blue logo at the left end of the dock'],
        ['Taskbar', 'The bar at the top of the screen'],
        ['System tray (clock, Wi-Fi, volume)', 'The top bar: the clock in the middle, Wi-Fi and volume on the right'],
        ['Action Center / quick settings', '{Super+A}'],
        ['Settings', '{Super+I}'],
        ['File Explorer', '**Files**, {Super+E}'],
        ['Task Manager', '**System monitor** (built into DMS), {Ctrl+Shift+Esc}'],
        ['Snipping Tool', '{Super+Shift+S} or {Print}'],
        ['Clipboard history', '{Super+V}'],
        ['Emoji panel', '{Super+.}, like Win+.'],
        ['Run dialog', '{Super+R}'],
        ['Lock', '{Super+L}'],
        ['Show desktop', '{Super+D}'],
        ['Projecting to a second screen', '{Super+P} switches to the next display profile'],
        ['Snap Layouts', 'Automatic tiling, plus {Super+Left} {Super+Right} {Super+Up}'],
        ['Task View / virtual desktops', '{Super+Tab}, and {Super+Ctrl+Left} / {Super+Ctrl+Right}'],
        ['Alt+Tab, Alt+F4, Ctrl+Alt+Del', 'The same: {Alt+Tab}, {Alt+F4}, {Ctrl+Alt+Del}'],
        ['Microsoft Store', '**Bazaar**'],
        ['Edge / Chrome', '**Helium**, a private Chromium browser. It installs at your first login. Chrome extensions work'],
        ['Choosing a browser profile', '{Super+B}. Once you have more than one profile or browser, links ask which one to use. The gear (or S) opens its settings'],
        ['Windows Update', 'Automatic. It never restarts your computer for you'],
        ['System Restore', 'Choose the previous version in the boot menu'],
        ['PowerToys Color Picker', '{Super+Shift+C}']
      ],
      after: [
        ['.exe programs don\'t run directly', 'Most popular apps have a Linux version in Bazaar. Many others work as web apps. Steam runs most Windows games on its own.'],
        ['Copy and paste are the same', '{Ctrl+C}, {Ctrl+V}. In a terminal, use {Ctrl+Shift+C} and {Ctrl+Shift+V}.']
      ]
    },
    mac: {
      lede: 'The ⌘ key on a Mac keyboard works as Super. Search for the thing you reach for.',
      rows: [
        ['Spotlight (⌘+Space)', '{Super+Space}, or tap {Super}'],
        ['⌘+Tab', '{Alt+Tab}'],
        ['⌘+Q', '{Super+Q} (terminals ask first)'],
        ['Mission Control', '{Super+Tab}, or swipe up with three fingers'],
        ['Spaces', 'Desktops: {Super+1} … {Super+0}, or swipe sideways with three fingers'],
        ['Launchpad', 'Pinch in with your thumb and three fingers'],
        ['Finder', '**Files**, {Super+E}'],
        ['Activity Monitor', '**System monitor** (built into DMS), {Ctrl+Shift+Esc}'],
        ['System Settings', '{Super+I}. Quick settings: {Super+A}'],
        ['Control Center', '{Super+A}'],
        ['Screenshot (⌘+Shift+4)', '{Super+Shift+S}'],
        ['Emoji & Symbols (Ctrl+⌘+Space)', '{Super+.}'],
        ['App Store', '**Bazaar**'],
        ['Dock', 'The dock at the bottom of the screen. The Oni Blue logo at its left end opens the launcher. Switch apps with {Alt+Tab} or {Super+Tab}'],
        ['The menu bar\'s app menus', 'Each app keeps its menus in its own window'],
        ['Time Machine', 'Rollback covers the system only. Use a backup app for your files']
      ],
      after: [
        ['Copy and paste use Ctrl, not ⌘', '{Ctrl+C}, {Ctrl+V}, {Ctrl+Z}, {Ctrl+S}. {Super} is for the system: opening apps, moving windows and switching desktops.']
      ]
    }
  };
  var LINUX = [
    ['No `sudo dnf install` on the system', 'The base is a read-only image. Get apps from Flathub. Put CLI tools in Homebrew (`brew`) or a toolbox or distrobox container. Layering RPMs with `rpm-ostree install` works, but it slows updates and is the last resort.'],
    ['Updates are whole images', 'They\'re built nightly and come in the background. They apply on restart, and the last version stays in the boot menu. `rpm-ostree status` shows what you\'re running.'],
    ['It reports itself as Oni Blue, built on Fedora', '`/etc/os-release` says `ID=oni-blue` and `ID_LIKE="fedora"`, like Bluefin. Install scripts that support Fedora read `ID_LIKE`. One that checks only `ID=fedora` may say "unsupported", so use its Fedora instructions or a toolbox.'],
    ['Hyprland uses its Lua config', '`~/.config/hypr/hyprland.lua`, not the old `.conf` format. DMS owns the files in `~/.config/hypr/dms/`: shortcuts, colors, monitors and window rules. Edit those in DMS Settings, not by hand, or DMS will overwrite them. Put your own tweaks in `binds-user.lua` and your own files.'],
    ['The session runs under uwsm', 'Apps start as systemd units. Start apps with `uwsm app -- <app>` in your binds. Log out with `uwsm stop`.'],
    ['The shell is fish', 'With starship, zoxide (`cd` jumps to folders you use often), eza and bat. `micro` is the default editor. bash is still there.'],
    ['The terminal is Ghostty', '{Super+T} opens it. The GNOME session has GNOME\'s own terminal.'],
    ['GNOME is a full second session', 'Pick it at the login screen. It has its own settings and doesn\'t share Hyprland\'s shortcuts.']
  ];
  // The demo terminal explains commands. It never pretends to run them.
  var CMDS = [
    [/^help$/, ['# Try: rpm-ostree status, cat /etc/os-release, sudo dnf install htop,', '# brew install htop, toolbox create, toolbox enter, ujust check-health,', '# ujust clean-system, uwsm app -- ghostty, uwsm stop, ls, cd, micro, clear']],
    [/^rpm-ostree status/, ['# Shows the system version you\'re running, the previous one kept', '# in the boot menu, and an update waiting for your next restart.']],
    [/^(sudo )?rpm-ostree (install|update)/, ['# rpm-ostree install layers an RPM onto the image. It works, but it', '# slows updates, so it\'s the last resort. Updates come on their own.']],
    [/^(sudo )?(dnf|yum)\b/, ['# Not on the base system: it\'s a read-only image.', '# Desktop apps: Bazaar (Flathub). CLI tools: brew, or a toolbox,', '# where dnf works as usual.']],
    [/^brew\b/, ['# Homebrew: the place for command-line tools. No restart needed.']],
    [/^toolbox create/, ['# Makes a Fedora container that matches this release.']],
    [/^toolbox enter/, ['# Steps inside your toolbox container.']],
    [/^toolbox\b/, ['# toolbox create, then toolbox enter.']],
    [/^distrobox\b/, ['# Another way to keep CLI tools in a container, away from the system.']],
    [/^cat \/etc\/os-release/, ['ID=oni-blue', 'ID_LIKE="fedora"', '# Scripts that support Fedora read ID_LIKE. One that checks only', '# ID=fedora may say "unsupported": use its Fedora steps or a toolbox.'], true],
    [/^ujust check-health/, ['# Checks updates, disks, space and services.']],
    [/^ujust clean-system/, ['# Frees up space safely.']],
    [/^ujust\b/, ['# Oni Blue\'s helper commands. Try ujust check-health.']],
    [/^uwsm app/, ['# Starts the app as a systemd unit. Use this form in your binds.']],
    [/^uwsm stop/, ['# Logs you out.']],
    [/^(ls|ll|lt)\b/, ['# ls, ll and lt run eza here.']],
    [/^(cd|z)\b/, ['# zoxide: cd jumps to folders you use often.']],
    [/^cat\b/, ['# cat runs bat here.']],
    [/^micro\b/, ['# The default editor.']],
    [/^bash\b/, ['# Still there. Terminals start fish, and bash stays the login shell.']],
    [/^ghostty\b/, ['# The main terminal. ' + 'Super+T opens it.']],
    [/^kitty\b/, ['# Not installed. Ghostty is the terminal: Super+T opens it.']],
    [/^(sudo|su)\b/, ['# The system files are read-only, so most sudo habits don\'t apply.', '# Type help for the commands this demo knows.']]
  ];
  var FROM = (function () {
    var panel = $('#from-panel'), q = $('#fromq'), lede = $('#from-lede'), cur = 'windows';
    function show(which) {
      cur = which;
      $$('#from .tab').forEach(function (t) {
        var on = t.dataset.from === which;
        t.setAttribute('aria-selected', String(on));
        t.tabIndex = on ? 0 : -1;
      });
      panel.setAttribute('aria-labelledby', 'tab-' + which);
      $('#fromsearch').hidden = which === 'linux';
      if (which === 'linux') { lede.textContent = 'The parts that work differently from a classic distro. Try a few commands.'; drawLinux(); }
      else { lede.textContent = FROMDATA[which].lede; draw(); }
    }
    function draw() {
      var d = FROMDATA[cur], term = q.value.trim().toLowerCase();
      var rows = d.rows.filter(function (r) { return !term || (r[0] + ' ' + r[1]).toLowerCase().indexOf(term) >= 0; });
      var h = '<div class="rows">';
      rows.forEach(function (r, i) {
        h += '<div class="row" style="animation-delay:' + Math.min(i, 12) * 25 + 'ms"><span class="from"><small>' + (cur === 'mac' ? 'On a Mac' : 'On Windows') + '</small>' + esc(r[0]) + '</span>' +
          '<svg class="arrow" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6"/></svg>' +
          '<span class="to">' + fmt(r[1]) + '</span></div>';
      });
      if (!rows.length) h += '<p class="empty">Nothing matches. Try “settings”, “files” or “screenshot”. Or press ' + comboHTML('Super+/') + ' on your desktop for every shortcut.</p>';
      h += '</div><div class="after">';
      d.after.forEach(function (a) {
        h += '<div class="callout"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 8v5M12 16.5v.5"/></svg><p><b>' + esc(a[0]) + '.</b> ' + fmt(a[1]) + '</p></div>';
      });
      panel.innerHTML = h + '</div>';
    }
    function drawLinux() {
      var h = '<div class="split"><div><div class="term-toy"><div class="tt-bar"><i></i><i></i><i></i><span>fish · a demo terminal that explains, never runs</span></div>' +
        '<div class="tt-out" id="ttout" aria-live="polite"><p class="c"># Type a command you\'d use on another distro. Type help for ideas.</p></div>' +
        '<form id="ttform" autocomplete="off"><span class="p">❯</span><label class="sr-only" for="ttin">Command</label><input id="ttin" spellcheck="false" placeholder="rpm-ostree status"></form></div>' +
        '<div class="chips" id="ttchips"></div></div><div class="notes">';
      LINUX.forEach(function (c) {
        h += '<div class="note"><span class="ni"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m7 9 3 3-3 3M12 15h5"/></svg></span><div><b>' + fmt(c[0]) + '</b><p>' + fmt(c[1]) + '</p></div></div>';
      });
      panel.innerHTML = h + '</div></div>';
      var out = $('#ttout'), form = $('#ttform'), inp = $('#ttin'), chips = $('#ttchips');
      function line(t, cls) { var p = el('p', cls); p.textContent = t; out.appendChild(p); out.scrollTop = out.scrollHeight; }
      function run(cmd) {
        cmd = cmd.trim();
        if (!cmd) return;
        var p = el('p', '', '<span class="p">❯</span> ' + esc(cmd)); out.appendChild(p);
        if (cmd === 'clear') { out.innerHTML = ''; return; }
        var hit = CMDS.filter(function (c) { return c[0].test(cmd); })[0];
        if (!hit) { line('# This demo knows a few commands. Type help to see them.', 'c'); return; }
        hit[1].forEach(function (t) { line(t, t.charAt(0) === '#' ? 'c' : 'o'); });
      }
      form.addEventListener('submit', function (e) { e.preventDefault(); run(inp.value); inp.value = ''; });
      ['rpm-ostree status', 'cat /etc/os-release', 'sudo dnf install htop', 'brew install htop', 'toolbox create', 'ujust check-health', 'uwsm app -- ghostty', 'help'].forEach(function (c) {
        var b = el('button', 'chip', esc(c)); b.type = 'button';
        b.addEventListener('click', function () {
          if (calm()) { run(c); return; }
          var i = 0; inp.value = '';
          var t = setInterval(function () {
            inp.value = c.slice(0, ++i);
            if (i >= c.length) { clearInterval(t); setTimeout(function () { run(c); inp.value = ''; }, 160); }
          }, 28);
        });
        chips.appendChild(b);
      });
    }
    $$('#from .tab').forEach(function (t) {
      t.addEventListener('click', function () { show(t.dataset.from); });
      t.addEventListener('keydown', function (e) {
        if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return;
        var tabs = $$('#from .tab'), i = tabs.indexOf(t);
        var n = tabs[(i + (e.key === 'ArrowRight' ? 1 : tabs.length - 1)) % tabs.length];
        n.focus(); show(n.dataset.from);
      });
    });
    q.addEventListener('input', function () { if (cur !== 'linux') draw(); });
    return { show: show, init: function () { show(S.path && S.path !== 'new' ? S.path : 'windows'); } };
  })();

  /* ---------------------------------------------------------- title bars */
  function initTitlebars() {
    var W = [
      { name: 'Helium', own: true, asks: false, def: 'auto', body: 'lines',
        say: { auto: 'Helium draws its own bar, with tabs and buttons. Auto adds nothing.', on: 'Forced On, it gets a second bar on top of its own. That\'s why Auto is the default.', off: 'Off looks the same as Auto here, because Helium brings its own bar.' } },
      { name: 'Ghostty', own: false, asks: false, def: 'on', body: 'term',
        say: { auto: 'Ghostty draws no bar and doesn\'t ask for one, so Auto would give it none.', on: 'Ghostty ships set to On, so it gets the slim bar with maximize and close.', off: 'No bar at all. Close it with Super+Q.' } },
      { name: 'Helium\'s profile picker', own: false, asks: true, def: 'auto', body: 'grid',
        say: { auto: 'This small window draws no bar of its own and asks for one, so Auto gives it ours.', on: 'On: the same slim bar, always.', off: 'Off: no bar, even though it asked.' } }
    ];
    var grid = $('#tbgrid');
    W.forEach(function (w, i) {
      var box = el('div', 'tb');
      var head = '<h3>' + esc(w.name) + '</h3>';
      var win = '<div class="tb-win"><div class="tb-bar"><span>' + esc(w.name) + '</span><span class="btns" aria-hidden="true"><i></i><i></i><i></i></span></div>' +
        (w.own ? '<div class="tb-own"><span class="tabchip">New tab</span><span class="tabchip" style="opacity:.6">Docs</span><span class="sp"></span><span class="wb"><i></i><i></i><i></i></span></div>' : '') +
        (w.body === 'term' ? '<div class="tb-body term"><p><span>❯</span> echo hello</p><p>hello</p></div>' : w.body === 'grid' ? '<div class="tb-body" style="grid-template-columns:1fr 1fr 1fr"><i style="height:38px;width:auto"></i><i style="height:38px;width:auto"></i><i style="height:38px;width:auto"></i></div>' : '<div class="tb-body"><i></i><i></i><i></i></div>') +
        '<div class="tb-double">Two title bars</div></div>';
      var seg = '<div class="seg" role="group" aria-label="Title bar for ' + esc(w.name) + '">' + ['auto', 'on', 'off'].map(function (m) {
        return '<button type="button" data-m="' + m + '">' + m.charAt(0).toUpperCase() + m.slice(1) + (m === w.def ? '<span class="sr-only"> (default)</span>' : '') + '</button>';
      }).join('') + '</div>';
      box.innerHTML = head + win + seg + '<p aria-live="polite"></p>';
      grid.appendChild(box);
      function set(m) {
        var bar = m === 'on' || (m === 'auto' && w.asks);
        var tw = $('.tb-win', box);
        tw.classList.toggle('nobar', !bar);
        tw.classList.toggle('double', bar && w.own);
        $$('.seg button', box).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.m === m)); });
        $('p', box).textContent = w.say[m];
      }
      $$('.seg button', box).forEach(function (b) { b.addEventListener('click', function () { set(b.dataset.m); }); });
      set(w.def);
    });
  }

  /* -------------------------------------------------------------- colors */
  var WALLS = [
    { id: 'procession', name: 'Procession', dark: ['#1A2847', '#2C3D63', '#4F8DF5'], light: ['#D7CCBB', '#BAAC96', '#2B5FD0'] },
    { id: 'city', name: 'City', dark: ['#121D36', '#1F2E52', '#F3ECE0'], light: ['#DDD5C7', '#CDC1AD', '#2B5FD0'] },
    { id: 'forest', name: 'Forest', dark: ['#121D36', '#1F2E52', '#E4EEFF'], light: ['#DDD5C7', '#C1B29A', '#8795B5'] },
    { id: 'dunes', name: 'Dunes', dark: ['#1A2847', '#2A3B63', '#4F8DF5'], light: ['#E7E0D5', '#BFB097', '#2B5FD0'] },
    { id: 'mark', name: 'The mark', dark: ['#121D36', '#2C3D63', '#2B5FD0'], light: ['#E7E0D5', '#BAAC96', '#4F8DF5'] },
    { id: 'moonrise', name: 'Moonrise', dark: ['#0F1B31', '#121D36', '#F3ECE0'], light: ['#D7CCBB', '#CDC1AD', '#8795B5'] },
    { id: 'terraces', name: 'Terraces', dark: ['#1A2847', '#2A3B63', '#E4EEFF'], light: ['#DDD5C7', '#BFB097', '#2B5FD0'] }
  ];
  function wallSrc(w, mode) { return '../../backgrounds/oni-blue/' + mode + '/oni-blue-' + w.id + '-' + mode + '.png'; }
  function wallFallback(w, mode) {
    var c = w[mode];
    return 'radial-gradient(120% 60% at 50% 120%, ' + c[1] + ' 45%, transparent 46%), radial-gradient(3% 5% at 70% 22%, ' + c[2] + ' 60%, transparent 70%), linear-gradient(' + c[0] + ', ' + c[0] + ')';
  }
  var COLORS = (function () {
    var desk = $('#cdesk'), a = $('#cwall-a'), b = $('#cwall-b'), wallsBox = $('#walls');
    var mode = 'dark', cur = 0, front = a, timer = null, mins = 0, visible = false;
    var ring = $('#rotprog');
    function paint(layer, w) {
      layer.innerHTML = '';
      layer.style.backgroundImage = wallFallback(w, mode);
      var img = new Image();
      img.alt = '';
      img.decoding = 'async';
      img.onerror = function () { img.remove(); };
      img.src = wallSrc(w, mode);
      layer.appendChild(img);
    }
    function apply(i, instant) {
      cur = (i + WALLS.length) % WALLS.length;
      var w = WALLS[cur], c = w[mode];
      var back = front === a ? b : a;
      paint(back, w);
      back.classList.remove('next'); front.classList.add('next');
      front = back;
      desk.style.setProperty('--t-bg', c[0]);
      desk.style.setProperty('--t-surface', c[1]);
      desk.style.setProperty('--t-primary', c[2]);
      desk.style.setProperty('--t-text', mode === 'dark' ? '#F3ECE0' : '#0A1020');
      $('#sw1').style.background = c[0]; $('#sw2').style.background = c[1]; $('#sw3').style.background = c[2];
      $('#swname').textContent = w.name + ', ' + mode;
      $$('.wthumb', wallsBox).forEach(function (t, k) { t.setAttribute('aria-pressed', String(k === cur)); });
      mins = 0; drawRing();
    }
    function thumbs() {
      wallsBox.innerHTML = '';
      WALLS.forEach(function (w, i) {
        var t = el('button', 'wthumb', '<span class="fb" style="background:' + wallFallback(w, mode) + '"></span>');
        t.type = 'button';
        t.setAttribute('aria-label', w.name + ' wallpaper');
        var img = new Image(); img.alt = ''; img.loading = 'lazy'; img.style.position = 'relative';
        img.onerror = function () { img.remove(); };
        img.src = wallSrc(w, mode);
        t.appendChild(img);
        t.addEventListener('click', function () { apply(i); });
        wallsBox.appendChild(t);
      });
    }
    function drawRing() { ring.style.strokeDashoffset = String(100.5 * (1 - mins / 15)); }
    function tick() {
      if (!visible || calm() || document.hidden) return;
      mins++;
      if (mins >= 15) apply(cur + 1); else drawRing();
    }
    $$('#cmode button').forEach(function (bt) {
      bt.addEventListener('click', function () {
        mode = bt.dataset.mode;
        $$('#cmode button').forEach(function (x) { x.setAttribute('aria-pressed', String(x === bt)); });
        thumbs(); apply(cur);
      });
    });
    $$('#cglass button').forEach(function (bt) {
      bt.addEventListener('click', function () {
        var solid = bt.dataset.glass === 'solid';
        desk.classList.toggle('solid', solid);
        $('#cglasslbl').textContent = solid ? 'Solid' : 'See-through';
        $$('#cglass button').forEach(function (x) { x.setAttribute('aria-pressed', String(x === bt)); });
      });
    });
    $('#rotbtn').addEventListener('click', function () { apply(cur + 1); });
    return {
      init: function () {
        thumbs(); apply(0, true);
        timer = setInterval(tick, 1000);
        var lbl = $('#rotbtn').parentNode;
        var note = el('small', 'hint', 'Sped up here: one second is one minute.');
        note.style.margin = '0';
        lbl.appendChild(note);
      },
      visible: function (v) { visible = v; }
    };
  })();

  /* ---------------------------------------------------------- workspaces */
  var WS = (function () {
    var desk = $('#wdesk'), track = $('#wtrack'), strip = $('#wstrip'), pills = $('#wpills'), live = $('#wlive'), ctl = $('#wctl');
    var ws = {}, cur = 1, carry = false, nid = 1;
    function say(h) { live.innerHTML = h; }
    function fresh() {
      ws = {}; for (var i = 1; i <= 10; i++) ws[i] = [];
      ws[1] = [{ id: nid++, app: 'helium' }, { id: nid++, app: 'term' }];
      ws[2] = [{ id: nid++, app: 'files' }, { id: nid++, app: 'editor' }];
      ws[3] = [{ id: nid++, app: 'video' }];
      cur = 1;
    }
    function used() { return Object.keys(ws).map(Number).filter(function (n) { return ws[n].length || n === cur; }); }
    function buildPage(n) {
      var p = el('div', 'ws-page' + (n === cur ? ' cur' : ''), '<span class="num">' + (n === 10 ? 0 : n) + '</span>');
      p.dataset.n = n;
      var tree = null;
      ws[n].forEach(function (w) { tree = insertLeaf(tree, null, w.id); });
      var rects = layout(tree, AREA, {});
      ws[n].forEach(function (w, i) {
        var e = winEl(w.app);
        e.style.transition = 'none';
        if (i === ws[n].length - 1) e.classList.add('focus');
        place(e, rects[w.id]);
        p.appendChild(e);
      });
      p.addEventListener('click', function () { if (desk.classList.contains('overview')) { desk.classList.remove('overview'); go(n); } });
      return p;
    }
    function render() {
      track.innerHTML = '';
      for (var n = 1; n <= 10; n++) track.appendChild(buildPage(n));
      track.style.transform = 'translateX(' + (-(cur - 1) * 100) + '%)';
      pills.innerHTML = used().map(function (n) { return '<i class="' + (n === cur ? 'on' : '') + '"></i>'; }).join('');
      strip.innerHTML = '';
      for (var k = 1; k <= 10; k++) {
        (function (k) {
          var b = el('button', 'slot' + (k === cur ? ' cur' : '') + (carry ? ' carry' : ''), '<span>' + (k === 10 ? 0 : k) + '</span><span class="mini">' + ws[k].map(function () { return '<i></i>'; }).join('') + '</span>');
          b.type = 'button';
          b.setAttribute('aria-label', 'Desktop ' + k + (ws[k].length ? ', ' + ws[k].length + ' window' + (ws[k].length > 1 ? 's' : '') : ', empty') + (k === cur ? ', current' : ''));
          if (k === cur) b.setAttribute('aria-current', 'true');
          b.addEventListener('click', function (e) { (carry || e.shiftKey) ? move(k) : go(k); });
          strip.appendChild(b);
        })(k);
      }
    }
    function go(n, how) {
      if (n < 1 || n > 10) return;
      cur = n; render();
      var w = ws[n];
      say((how || '') + 'Desktop <b>' + n + '</b>' + (w.length ? ': ' + w.map(function (x) { return APPS[x.app].name; }).join(', ') + '.' : ', empty and ready.'));
    }
    function step(d) {
      var u = used(), i = u.indexOf(cur), n = u[i + d];
      if (n == null) { say('No more desktops in use in that direction.'); return; }
      go(n, comboHTML(d > 0 ? 'Super+Ctrl+Right' : 'Super+Ctrl+Left') + ' ');
    }
    function fresh1() {
      for (var n = 1; n <= 10; n++) if (!ws[n].length && n !== cur) { go(n, comboHTML('Super+Ctrl+D') + ' '); return; }
      say('All ten desktops have something on them.');
    }
    function move(n) {
      if (n === cur) { say('That window is already on desktop ' + n + '.'); return; }
      var w = ws[cur].pop();
      if (!w) { say('This desktop has no window to carry. Pick one that does.'); return; }
      ws[n].push(w);
      var from = cur;
      cur = n; render();
      say(comboHTML('Super+Shift+' + (n === 10 ? 0 : n)) + ' carried <b>' + APPS[w.app].name + '</b> from desktop ' + from + ' to desktop ' + n + ', and you went with it.');
    }
    function overview() {
      var on = !desk.classList.contains('overview');
      desk.classList.toggle('overview', on);
      say(on ? comboHTML('Super+Tab') + ' <b>Overview.</b> Click a desktop to go there.' : 'Back to desktop ' + cur + '.');
    }
    // Drag sideways like a three-finger swipe.
    var sx = null, dx = 0;
    desk.addEventListener('pointerdown', function (e) {
      if (desk.classList.contains('overview') || e.button !== 0) return;
      sx = e.clientX; dx = 0; track.style.transition = 'none';
      desk.setPointerCapture && desk.setPointerCapture(e.pointerId);
    });
    desk.addEventListener('pointermove', function (e) {
      if (sx == null) return;
      dx = e.clientX - sx;
      var edge = (cur === 1 && dx > 0) || (cur === 10 && dx < 0) ? 0.25 : 1;
      track.style.transform = 'translateX(calc(' + (-(cur - 1) * 100) + '% + ' + dx * edge + 'px))';
    });
    function end() {
      if (sx == null) return;
      sx = null; track.style.transition = '';
      var wdt = desk.clientWidth;
      if (dx < -wdt * 0.12 && cur < 10) go(cur + 1, 'Swiped to ');
      else if (dx > wdt * 0.12 && cur > 1) go(cur - 1, 'Swiped to ');
      else track.style.transform = 'translateX(' + (-(cur - 1) * 100) + '%)';
    }
    desk.addEventListener('pointerup', end);
    desk.addEventListener('pointercancel', end);
    desk.addEventListener('keydown', function (e) {
      var m = /^Digit(\d)$/.exec(e.code), handled = true;
      if (m) { var n = Number(m[1]) || 10; e.shiftKey ? move(n) : go(n, comboHTML('Super+' + m[1]) + ' '); }
      else if (e.key === 'ArrowRight') step(1);
      else if (e.key === 'ArrowLeft') step(-1);
      else if (e.key.toLowerCase() === 'd') fresh1();
      else if (e.key.toLowerCase() === 'o') overview();
      else if (e.key === 'Escape' && desk.classList.contains('overview')) overview();
      else handled = false;
      if (handled) e.preventDefault();
    });
    function drawCtl() {
      ctl.innerHTML = '';
      [['Super+Ctrl+Left', 'Previous', function () { step(-1); }],
        ['Super+Ctrl+Right', 'Next', function () { step(1); }],
        ['Super+Ctrl+D', 'New desktop', fresh1],
        ['Super+Tab', 'Overview', overview]].forEach(function (c) {
        var b = el('button', 'ctl', comboHTML(c[0]) + '<span>' + c[1] + '</span>'); b.type = 'button';
        b.addEventListener('click', c[2]); ctl.appendChild(b);
      });
      var cb = el('button', 'ctl' + (carry ? ' on' : ''), comboHTML('Super+Shift') + '<span>Carry the window</span>');
      cb.type = 'button'; cb.setAttribute('aria-pressed', String(carry));
      cb.addEventListener('click', function () {
        carry = !carry; cb.classList.toggle('on', carry); cb.setAttribute('aria-pressed', String(carry));
        render();
        say(carry ? 'Carry is on: pick a desktop number below and the window you\'re in goes there with you.' : 'Carry is off. Numbers below just jump.');
      });
      ctl.appendChild(cb);
      var rb = el('button', 'ctl', '<span>Start over</span>'); rb.type = 'button';
      rb.addEventListener('click', function () { fresh(); desk.classList.remove('overview'); render(); say('You\'re on desktop <b>1</b>.'); });
      ctl.appendChild(rb);
    }
    REDRAW.push(drawCtl);
    return { init: function () { fresh(); render(); drawCtl(); } };
  })();

  /* ------------------------------------------------- safety: 3 versions */
  function initSafe() {
    var comets = $('#ocomets'), status = $('#safestatus'), menu = $('#bootmenu');
    var st, rot = 0, busy = false;
    function reset() {
      st = { now: 2, before: 1, next: null, phase: 0 };
      rot = 0; comets.style.transition = 'none'; comets.style.transform = 'rotate(0deg)';
      menu.classList.remove('open');
      labels(); steps();
      status.innerHTML = 'You\'re running <b>Version 2</b>. Your files sit in the open center, apart from the system. Press step 1.';
    }
    function labels() {
      $('#vnow').textContent = 'Version ' + st.now;
      $('#vbefore').textContent = st.before ? 'Version ' + st.before : 'nothing yet';
      $('#vnext').textContent = st.next ? 'Version ' + st.next + (st.phase === 0.5 ? ', downloading' : ', ready') : 'nothing waiting';
    }
    function steps() {
      $$('#steps .step').forEach(function (b) {
        var n = Number(b.dataset.step);
        var ok = (n === 1 && st.phase === 0) || (n === 2 && st.phase === 1) || (n === 3 && st.phase === 2);
        b.disabled = !ok || busy;
        b.classList.toggle('done', st.phase >= n && n < 3 || (n === 3 && st.phase === 3));
      });
      $('#failbtn').disabled = st.phase !== 1 || busy;
    }
    function lit(id) {
      var l = $(id); l.classList.add('lit');
      setTimeout(function () { l.classList.remove('lit'); }, calm() ? 400 : 1400);
    }
    function pulseFiles() {
      var f = $('#lfiles'); f.classList.remove('pulse'); void f.offsetWidth; f.classList.add('pulse');
    }
    function turn(deg, ms, cb) {
      busy = true; steps();
      rot += deg;
      comets.style.transition = calm() ? 'none' : 'transform ' + ms + 'ms ' + (deg > 0 ? 'cubic-bezier(.65,0,.35,1)' : 'cubic-bezier(.45,0,.4,1)');
      comets.style.transform = 'rotate(' + rot + 'deg)';
      pulseFiles();
      setTimeout(function () { busy = false; cb && cb(); steps(); }, calm() ? 0 : ms + 60);
    }
    $$('#steps .step').forEach(function (b) {
      b.addEventListener('click', function () {
        var n = Number(b.dataset.step);
        if (n === 1) {
          st.next = st.now + 1; st.phase = 0.5; labels(); lit('#lnext'); busy = true; steps();
          status.innerHTML = 'Downloading <b>Version ' + st.next + '</b> in the background. Nothing changes while you work.';
          later(function () {
            st.phase = 1; busy = false; labels(); steps();
            status.innerHTML = '<b>Update ready.</b> It installs the next time you restart. Your current version stays in the boot menu.';
          }, 1500);
        } else if (n === 2) {
          status.innerHTML = 'Restarting…';
          turn(120, 1000, function () {
            st.before = st.now; st.now = st.next; st.next = null; st.phase = 2; labels(); lit('#lnow'); lit('#lbefore');
            status.innerHTML = 'You\'re on <b>Version ' + st.now + '</b>. Version ' + st.before + ' stays in the boot menu, just in case. Your files didn\'t move.';
          });
        } else if (n === 3) {
          menu.classList.add('open');
          $('#bootnow').textContent = 'Oni Blue (Version ' + st.now + ')';
          $('#bootbefore').textContent = 'Oni Blue (Version ' + st.before + ', previous)';
          $('#bootbefore').focus();
          status.innerHTML = 'Restart and hold Shift: the boot menu lists both versions. Pick the previous one.';
        }
      });
    });
    $('#bootbefore').addEventListener('click', function () {
      menu.classList.remove('open');
      turn(-120, 1300, function () {
        var t = st.now; st.now = st.before; st.before = t; st.phase = 3; labels(); lit('#lnow');
        status.innerHTML = 'Back on <b>Version ' + st.now + '</b>, exactly as it was. Your files were never touched.';
      });
    });
    $('#bootnow').addEventListener('click', function () {
      menu.classList.remove('open');
      status.innerHTML = 'Still on <b>Version ' + st.now + '</b>. Nothing changed.';
    });
    $('#failbtn').addEventListener('click', function () {
      status.innerHTML = 'Restarting into Version ' + st.next + '…';
      turn(120, 1000, function () {
        status.innerHTML = 'Version ' + st.next + ' didn\'t start properly…';
        setTimeout(function () {
          turn(-120, 1300, function () {
            st.next = null; st.phase = 0; labels(); lit('#lnow');
            status.innerHTML = 'It couldn\'t start properly, so <b>your PC went back to Version ' + st.now + ' by itself</b>. Your files were never touched.';
          });
        }, calm() ? 0 : 900);
      });
    });
    $('#safereset').addEventListener('click', reset);
    var ro = 0, msgs = ['Blocked. The system files are read-only, so apps can\'t damage them.', 'Still blocked. Updates can\'t damage them either: each update is a complete new copy.', 'Read-only, every time. Your own files live in your home folder, which you can change freely.'];
    $('#robtn').addEventListener('click', function () {
      var m = $('#romsg');
      m.textContent = msgs[ro++ % msgs.length];
      m.classList.remove('bump'); void m.offsetWidth; m.classList.add('bump');
    });
    reset();
  }

  /* ---------------------------------------------------------------- apps */
  function initApps() {
    var IC = {
      store: '<path d="M5 8h14l-1.2 11.2a2 2 0 0 1-2 1.8H8.2a2 2 0 0 1-2-1.8z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
      box: '<path d="M21 8 12 3 3 8v8l9 5 9-5z"/><path d="M3 8l9 5 9-5M12 13v8"/>',
      phone: '<rect x="7" y="2" width="10" height="20" rx="2.5"/><path d="M11 18h2"/>',
      term: '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="m7 9 3 3-3 3M12 15h5"/>'
    };
    function ic(k) { return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + IC[k] + '</svg>'; }
    var A = [
      { k: 'desktop', icon: 'store', q: 'Desktop apps', sub: 'Browsers, chat, office, games, creative apps', a: 'Bazaar', t: 'The app store. Apps come from Flathub and update daily on their own.' },
      { k: 'appimage', icon: 'box', q: 'An AppImage', sub: 'An app that\'s only offered as an AppImage', a: 'Gear Lever', t: 'It installs and updates AppImages.' },
      { k: 'android', icon: 'phone', q: 'Android apps', sub: 'Optional', a: 'Waydroid', t: 'Optional. The installer asks: not now, Android without Google (Aurora Store and F-Droid), or Google Play. Change it later: type `ujust setup-android` in a terminal.' },
      { k: 'cli', icon: 'term', q: 'Command-line and developer tools', sub: 'brew, containers', a: 'Homebrew or a toolbox', t: 'Homebrew: `brew install <name>`. Or a toolbox container: `toolbox create`, then `toolbox enter`.' }
    ];
    var box = $('#want'), ans = $('#wantans');
    function pick(x) {
      $$('button', box).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.k === x.k)); });
      ans.innerHTML = '<div class="big">' + ic(x.icon) + '</div><div><h3>' + esc(x.a) + '</h3><p>' + fmt(x.t) + '</p></div>';
    }
    A.forEach(function (x) {
      var b = el('button', '', ic(x.icon) + '<b>' + esc(x.q) + '</b><small style="color:var(--muted);font-size:.82rem">' + esc(x.sub) + '</small>');
      b.type = 'button'; b.dataset.k = x.k;
      b.addEventListener('click', function () { pick(x); });
      box.appendChild(b);
    });
    pick(A[0]);
    initHave();
  }

  /* What comes with Oni Blue. fh: downloads from Flathub at first start (flatpaks.list);
     the rest are in the image. Keep in step with flatpaks.list and packages.txt. */
  var HAVE = [
    { g: 'Get and manage apps', apps: [
      { n: 'Bazaar', fh: 1, t: 'The app store. Search for an app, install it, and it updates by itself.' },
      { n: 'Warehouse', fh: 1, t: 'Every app you have, with its size and data. Remove leftovers, go back to an older version, or add another app source.' },
      { n: 'Flatseal', fh: 1, t: 'See and change what each app may use: your files, camera, microphone, the internet.' },
      { n: 'Gear Lever', fh: 1, t: 'For apps that come as an AppImage. It adds them to the launcher and keeps them updated.' }
    ] },
    { g: 'Everyday', apps: [
      { n: 'Files', t: 'Your files and folders. Drives and USB sticks show up here too.' },
      { n: 'Text Editor', fh: 1, t: 'Notes and plain text files.' },
      { n: 'Calculator', fh: 1, t: 'Sums, plus a scientific mode and unit conversion.' },
      { n: 'Image Viewer', fh: 1, t: 'Opens photos and pictures.' },
      { n: 'Camera', fh: 1, t: 'Takes photos and videos with your webcam.' },
      { n: 'Celluloid', fh: 1, t: 'Plays videos and music. It opens nearly any format.' },
      { n: 'File Roller', fh: 1, t: 'Opens and makes archives: zip, 7z, tar, and opens rar too.' },
      { n: 'Akizip', fh: 1, t: 'A modern look for 7-Zip: makes and opens 7z, zip and tar, and opens rar, gz, bz2 and xz.' },
      { n: 'PDF Viewer', t: 'Reads PDFs: search, zoom, print and fill in forms. Oni Blue\'s own.' },
      { n: 'ArtCraft launcher', src: 'If you added it', t: 'Office, photo, video, design and 3D apps to pick from: WordCraft, PhotoCraft, FilmCraft, CADCraft and more. Add or remove it: ujust artcraft on|off.' },
      { n: 'KeePassXC', t: 'A password manager. Your passwords stay in one locked file on this computer.' },
      { n: 'Ghostty', t: 'The terminal, for typed commands.' }
    ] },
    { g: 'Disks and storage', apps: [
      { n: 'Disk Usage Analyzer', fh: 1, t: 'A picture of what fills your disk.' },
      { n: 'QDirStat', t: 'The same in detail: find the biggest files and folders.' },
      { n: 'Disks', t: 'Format a drive, check its health, or make a disk image.' },
      { n: 'Impression', fh: 1, t: 'Writes an installer (.iso file) to a USB stick.' }
    ] },
    { g: 'In the terminal', apps: [
      { n: 'Archive tools', t: '`7z` (7-Zip), `zip`, `unzip`, `unar` (rar and more), `xz` and `zstd`.' },
      { n: 'Homebrew', t: 'Command-line tools: `brew install <name>`.' },
      { n: 'Toolbox', t: 'A container with its own package manager: `toolbox create`, then `toolbox enter`.' }
    ] }
  ];
  function initHave() {
    var box = $('#have');
    HAVE.forEach(function (grp) {
      var g = el('div', 'have-g');
      g.appendChild(el('h4', '', esc(grp.g)));
      var list = el('div', 'have-list');
      grp.apps.forEach(function (a) {
        list.appendChild(el('div', 'have-app', '<div class="have-top"><b>' + esc(a.n) + '</b><span class="src' + (a.fh ? ' fh' : '') + '">' +
          esc(a.src || (a.fh ? 'Flathub' : 'Built in')) + '</span></div><p>' + fmt(a.t) + '</p>'));
      });
      g.appendChild(list);
      box.appendChild(g);
    });
    // The welcome app passes on how the first-start download is going (/run/oni-blue/apps)
    var st = String((window.oniDefaults || {}).apps || '').split(' '), n = st[1] || '';
    var apps = n === '1' ? '1 app' : n + ' apps';
    var msg = { waiting: 'Waiting for the internet. Connect, and Oni Blue downloads ' + apps + ' from Flathub.',
                installing: 'Downloading ' + apps + ' now. Each one shows up in the launcher as it finishes.',
                retry: 'Some apps didn\'t download. Oni Blue tries again in 5 minutes.' }[st[0]];
    if (msg) { var p = $('#havenow'); p.textContent = msg; p.hidden = false; }
  }

  /* ------------------------------------------------------------ keyboard */
  var ROWS = [
    [['Esc', 1], [null, 0.4], ['F1', .95], ['F2', .95], ['F3', .95], ['F4', .95], [null, .3], ['F5', .95], ['F6', .95], ['F7', .95], ['F8', .95], [null, .3], ['F9', .95], ['F10', .95], ['F11', .95], ['F12', .95], [null, .3], ['Print', 1.05, 'PrtSc'], ['Del', 1.05]],
    [['`', 1], ['1', 1], ['2', 1], ['3', 1], ['4', 1], ['5', 1], ['6', 1], ['7', 1], ['8', 1], ['9', 1], ['0', 1], ['-', 1], ['=', 1], ['Backspace', 2, '⌫']],
    [['Tab', 1.5], ['Q', 1], ['W', 1], ['E', 1], ['R', 1], ['T', 1], ['Y', 1], ['U', 1], ['I', 1], ['O', 1], ['P', 1], ['[', 1], [']', 1], ['\\', 1.5]],
    [['Caps', 1.75], ['A', 1], ['S', 1], ['D', 1], ['F', 1], ['G', 1], ['H', 1], ['J', 1], ['K', 1], ['L', 1], [';', 1], ["'", 1], ['Enter', 2.25]],
    [['Shift', 2.25], ['Z', 1], ['X', 1], ['C', 1], ['V', 1], ['B', 1], ['N', 1], ['M', 1], [',', 1], ['.', 1], ['/', 1], ['Shift', 2.75]],
    [['Ctrl', 1.25], ['Super', 1.25], ['Alt', 1.25], ['Space', 4.5, ' '], ['Alt', 1.25], ['Super', 1.25], ['Ctrl', 1.25], ['Left', .75], ['Up', .75], ['Down', .75], ['Right', .75]]
  ];
  var CODEMAP = {
    Escape: 'Esc', PrintScreen: 'Print', Delete: 'Del', Backquote: '`', Minus: '-', Equal: '=', Backspace: 'Backspace',
    Tab: 'Tab', BracketLeft: '[', BracketRight: ']', Backslash: '\\', CapsLock: 'Caps', Semicolon: ';', Quote: "'",
    Enter: 'Enter', Comma: ',', Period: '.', Slash: '/', Space: 'Space', ArrowLeft: 'Left', ArrowRight: 'Right',
    ArrowUp: 'Up', ArrowDown: 'Down', ShiftLeft: 'Shift', ShiftRight: 'Shift', ControlLeft: 'Ctrl', ControlRight: 'Ctrl',
    AltLeft: 'Alt', AltRight: 'Alt', MetaLeft: 'Super', MetaRight: 'Super', OSLeft: 'Super', OSRight: 'Super'
  };
  function codeKey(code) {
    var m = /^Key([A-Z])$/.exec(code) || /^Digit(\d)$/.exec(code) || /^(F\d{1,2})$/.exec(code) || /^Numpad(\d)$/.exec(code);
    return m ? m[1] : (CODEMAP[code] || null);
  }
  var KB = (function () {
    var kb = $('#kb'), out = $('#readout'), quizBox = $('#quiz');
    var latched = [], phys = [], keysUsed = false, quiz = null, mode = 'explore';
    function held() { var h = latched.slice(); phys.forEach(function (m) { if (h.indexOf(m) < 0) h.push(m); }); return h; }
    function draw() {
      kb.innerHTML = '';
      ROWS.forEach(function (r) {
        var row = el('div', 'kb-row');
        r.forEach(function (k) {
          if (!k[0]) { var g = el('span', 'key gap'); g.style.setProperty('--w', k[1]); g.setAttribute('aria-hidden', 'true'); row.appendChild(g); return; }
          var isMod = MODS.indexOf(k[0]) >= 0;
          var b = el('button', 'key' + (isMod ? ' mod' : ''));
          b.type = 'button'; b.tabIndex = -1;
          b.style.setProperty('--w', k[1]);
          b.dataset.k = k[0];
          var lab = k[2] != null ? k[2] : (k[0] === 'Super' ? (S.path === 'mac' ? '⌘' : 'Super') : (LABEL[k[0]] || k[0]));
          b.innerHTML = esc(lab) + (k[0] === 'Super' && S.path === 'mac' ? '<span class="sub">Super</span>' : '');
          b.setAttribute('aria-label', k[0] === ' ' ? 'Space' : k[0]);
          b.addEventListener('mousedown', function (e) { e.preventDefault(); });
          b.addEventListener('click', function () { isMod ? toggleMod(k[0]) : press(held(), k[0]); });
          row.appendChild(b);
        });
        kb.appendChild(row);
      });
      paint();
    }
    function litKeys(h) {
      var set = {};
      Object.keys(BYCOMBO).forEach(function (c) {
        var ps = c.split('+'), key = ps[ps.length - 1];
        if (MODS.indexOf(key) >= 0) return;
        var mods = ps.slice(0, -1);
        if (mods.length === h.length && h.every(function (m) { return mods.indexOf(m) >= 0; })) set[key] = 1;
      });
      return set;
    }
    function paint() {
      var h = held(), lit = mode === 'explore' ? litKeys(h) : {};
      $$('.key', kb).forEach(function (b) {
        var k = b.dataset.k;
        if (!k) return;
        b.classList.toggle('held', h.indexOf(k) >= 0);
        b.classList.toggle('lit', !!lit[k] || (mode === 'explore' && k === 'Super' && !h.length));
        if (MODS.indexOf(k) >= 0) b.setAttribute('aria-pressed', String(h.indexOf(k) >= 0));
      });
      if (mode === 'explore' && !out.dataset.locked) idle(h, lit);
    }
    function idle(h, lit) {
      out.classList.remove('hit');
      if (!h.length) {
        out.innerHTML = '<div class="rc">' + comboHTML('Super') + '</div><div><div class="ra">Start with Super</div><div class="rs">Click it, or any key. ' + (S.path === 'mac' ? 'On a Mac keyboard, ⌘ is Super. ' : '') + 'Lit keys do something.</div></div>';
        return;
      }
      var n = Object.keys(lit).length;
      var extra = (h.length === 1 && h[0] === 'Super') ? ' Click Super again to let go: a tap of Super alone opens the launcher.' : ' Click a held key again to let go.';
      out.innerHTML = '<div class="rc">' + comboHTML(canon(h, null)) + '<span class="plus"> + …</span></div><div><div class="ra">' + (n ? n + ' key' + (n > 1 ? 's' : '') + ' do something now' : 'Nothing on this mix yet') + '</div><div class="rs">' + (n ? 'They\'re lit. Click one.' : 'Add or drop a key.') + extra + '</div></div>';
    }
    function toggleMod(m) {
      var i = latched.indexOf(m);
      if (i >= 0) {
        latched.splice(i, 1);
        if (m === 'Super' && !keysUsed && !latched.length) { press([], null, true); return; }
      } else {
        latched.push(m);
        if (latched.length === 1) keysUsed = false;
      }
      delete out.dataset.locked;
      paint();
    }
    function flash(k) {
      $$('.key', kb).forEach(function (b) {
        if (b.dataset.k === k) { b.classList.add('down'); setTimeout(function () { b.classList.remove('down'); }, 180); }
      });
    }
    function press(mods, key, superTap) {
      keysUsed = true;
      var c = superTap ? 'Super' : canon(mods, key);
      if (key) flash(key); else flash('Super');
      if (mode === 'quiz') { answer(c); return; }
      var hit = BYCOMBO[c];
      out.dataset.locked = '1';
      out.classList.toggle('hit', !!hit);
      var shown = superTap ? 'Super' : c;
      if (hit) {
        out.innerHTML = '<div class="rc">' + comboHTML(shown) + '</div><div><div class="ra">' + esc(hit.act) + '</div><div class="rs">' + (hit.sys ? 'A desktop shortcut. Change it in DMS Settings → Keybinds.' : 'An app shortcut: it works inside apps.') + '</div></div>';
      } else {
        out.innerHTML = '<div class="rc">' + comboHTML(shown) + '</div><div><div class="ra">Nothing here by default</div><div class="rs">' + (MODS.some(function (m) { return mods.indexOf(m) >= 0; }) ? 'It\'s free. Give it a job in DMS Settings → Keybinds.' : 'On its own, a key just types. Hold Super, Ctrl or Alt first.') + '</div></div>';
      }
    }
    // Real keys, when the keyboard has focus.
    var superAlone = false;
    kb.addEventListener('keydown', function (e) {
      var k = codeKey(e.code);
      if (!k) return;
      var mods = [];
      if (e.ctrlKey) mods.push('Ctrl'); if (e.altKey) mods.push('Alt'); if (e.shiftKey) mods.push('Shift'); if (e.metaKey) mods.push('Super');
      if (k === 'Tab' && !e.ctrlKey && !e.altKey && !e.metaKey) return; // keep Tab for moving around the page
      e.preventDefault();
      if (MODS.indexOf(k) >= 0) {
        if (phys.indexOf(k) < 0) phys.push(k);
        superAlone = k === 'Super' && mods.length <= 1;
        delete out.dataset.locked; paint();
        return;
      }
      superAlone = false;
      press(mods.filter(function (m) { return m !== k; }), k);
    });
    kb.addEventListener('keyup', function (e) {
      var k = codeKey(e.code);
      if (MODS.indexOf(k) < 0) return;
      phys = phys.filter(function (m) { return m !== k; });
      if (k === 'Super' && superAlone) { superAlone = false; press([], null, true); }
      paint();
    });
    kb.addEventListener('blur', function () { phys = []; paint(); });

    /* quiz */
    var POOL = SC.filter(function (s) { return s[3]; });
    function shuffle(a) { a = a.slice(); for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)); var t = a[i]; a[i] = a[j]; a[j] = t; } return a; }
    function startQuiz() {
      quiz = { qs: shuffle(POOL).slice(0, 8), i: 0, score: 0, done: false, wait: false };
      latched = []; paint(); askQ();
    }
    function askQ() {
      var q = quiz.qs[quiz.i];
      quizBox.innerHTML = '<div class="qmeta"><span>Question ' + (quiz.i + 1) + ' of ' + quiz.qs.length + '</span><span>Score ' + quiz.score + (S.quizBest ? ' · Best ' + S.quizBest : '') + '</span></div>' +
        '<div class="qbar"><i style="width:' + (quiz.i / quiz.qs.length * 100) + '%"></i></div>' +
        '<p class="qq">' + esc(q[3]) + '</p><p class="hint" style="margin:0">Click the keys below: modifiers first, then the key. For a tap of Super, click Super twice.</p>' +
        '<p class="qres" aria-live="polite"></p><div class="controls" style="margin:0"><button class="ctl" type="button" id="qskip">Show me</button></div>';
      $('#qskip').addEventListener('click', function () { reveal(false); });
      out.innerHTML = '<div class="rc">' + comboHTML('Super') + '<span class="plus"> ?</span></div><div><div class="ra">' + esc(q[3]) + '</div><div class="rs">Your answer shows here.</div></div>';
      out.classList.remove('hit');
    }
    function same(c, q) {
      var a = BYCOMBO[c];
      return a && a.act.replace(' (tap and release)', '') === q[2].replace(' (tap and release)', '');
    }
    function answer(c) {
      if (!quiz || quiz.done || quiz.wait) return;
      var q = quiz.qs[quiz.i];
      latched = []; paint();
      out.innerHTML = '<div class="rc">' + comboHTML(c) + '</div><div><div class="ra">' + esc(BYCOMBO[c] ? BYCOMBO[c].act : 'Nothing by default') + '</div><div class="rs">' + (same(c, q) ? 'That\'s it.' : 'Not this one.') + '</div></div>';
      if (same(c, q)) { quiz.score++; reveal(true, c); }
      else { $('.qres', quizBox).className = 'qres'; $('.qres', quizBox).innerHTML = 'Not quite. Try again, or press <b>Show me</b>.'; }
    }
    function reveal(ok, c) {
      var q = quiz.qs[quiz.i];
      quiz.wait = true;
      var r = $('.qres', quizBox);
      r.className = 'qres' + (ok ? ' ok' : '');
      r.innerHTML = (ok ? 'Right: ' : 'It\'s ') + comboHTML(c || q[1]) + (ok ? '' : ' (' + esc(q[2]) + ')');
      out.classList.toggle('hit', ok);
      if (!ok) splitCombo(q[1]).forEach(function (k) { flash(k); });
      var sk = $('#qskip'); sk.textContent = 'Next'; sk.onclick = next;
      if (ok) setTimeout(function () { if (quiz && quiz.wait) next(); }, calm() ? 900 : 1300);
    }
    function next() {
      if (!quiz) return;
      quiz.wait = false; quiz.i++;
      if (quiz.i < quiz.qs.length) { askQ(); return; }
      quiz.done = true;
      if (quiz.score > S.quizBest) { S.quizBest = quiz.score; save(); }
      quizBox.innerHTML = '<div class="qbar"><i style="width:100%"></i></div><p class="qq">' + quiz.score + ' of ' + quiz.qs.length + '</p><p>' +
        (quiz.score === quiz.qs.length ? 'Every one. You know your way around.' : quiz.score >= 5 ? 'Nicely done. The rest will come with use.' : 'A fine start. Super+/ shows the list whenever you need it.') +
        '</p><div class="controls" style="margin:0"><button class="ctl" type="button" id="qagain">Again</button></div>';
      $('#qagain').addEventListener('click', startQuiz);
    }
    $$('#kbmode button').forEach(function (b) {
      b.addEventListener('click', function () {
        mode = b.dataset.mode;
        $$('#kbmode button').forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
        quizBox.hidden = mode !== 'quiz';
        latched = []; delete out.dataset.locked;
        if (mode === 'quiz') startQuiz(); else { quiz = null; paint(); }
      });
    });

    // Mouse and touchpad
    function mouseNotes() {
      $('#mouse').innerHTML = [
        ['Super + drag', 'Move a window'],
        ['Super + right-drag', 'Resize a window'],
        ['Super + scroll wheel', 'Next or previous desktop'],
        ['Three fingers sideways', 'Switch desktop on a touchpad'],
        ['Three fingers up / down', 'Open / close the overview of desktops and windows'],
        ['Pinch in / spread out', 'With your thumb and three fingers: all apps / show the desktop'],
        ['Two-finger click', 'Right-click'],
        ['Change gestures', 'Settings → Plugins → Gestures']
      ].map(function (m) { return '<div class="note"><span class="ni"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><rect x="6" y="3" width="12" height="18" rx="6"/><path d="M12 7v3"/></svg></span><div><b>' + esc(m[0].replace('Super', keyLabel('Super'))) + '</b><p>' + esc(m[1]) + '</p></div></div>'; }).join('');
    }
    // Full list
    function allList() {
      var term = ($('#allq').value || '').trim().toLowerCase();
      var groups = {};
      SC.forEach(function (s) {
        if (s[4]) return;
        (groups[s[0]] = groups[s[0]] || []).push([s[1], s[2]]);
      });
      groups.Desktops.push(['Super+1', 'Go to desktop 1 to 10 (Super+1 … Super+0)']);
      groups.Desktops.push(['Super+Shift+1', 'Move the window to desktop 1 to 10 (Super+Shift+1 … 0)']);
      var h = '';
      Object.keys(groups).forEach(function (g) {
        var items = groups[g].filter(function (it) { return !term || (it[0] + ' ' + it[1] + ' ' + g).toLowerCase().indexOf(term) >= 0; });
        if (!items.length) return;
        h += '<div class="all-group"><h3>' + esc(g) + '</h3>' + items.map(function (it) {
          return '<div class="all-item"><span>' + esc(it[1]) + '</span>' + comboHTML(it[0]) + '</div>';
        }).join('') + '</div>';
      });
      $('#alllist').innerHTML = h || '<p class="empty">Nothing matches.</p>';
    }
    $('#allq').addEventListener('input', allList);
    var ESS = [['Super', 'Launcher'], ['Super+B', 'Browser picker'], ['Super+T', 'Terminal'], ['Super+E', 'Files'], ['Super+W', 'Wallpaper'], ['Super+I', 'Settings'], ['Super+A', 'Quick settings'], ['Super+N', 'Notifications'], ['Super+V', 'Clipboard'], ['Super+.', 'Emoji'], ['Super+/', 'All shortcuts'], ['Super+Q', 'Close'], ['Super+Shift+S', 'Screenshot']];
    function essentials() {
      var e = $('#essentials'); e.innerHTML = '';
      ESS.forEach(function (x) {
        var b = el('button', 'ess', comboHTML(x[0]) + '<span>' + esc(x[1]) + '</span>'); b.type = 'button';
        b.addEventListener('click', function () {
          if (mode === 'quiz') return;
          var ps = splitCombo(x[0]), mods = ps.filter(function (p) { return MODS.indexOf(p) >= 0; }), key = ps.filter(function (p) { return MODS.indexOf(p) < 0; })[0] || null;
          latched = []; paint();
          mods.forEach(function (m, i) { setTimeout(function () { flash(m); }, i * 90); });
          setTimeout(function () { key ? press(mods, key) : press([], null, true); }, mods.length * 90);
        });
        e.appendChild(b);
      });
    }
    REDRAW.push(function () { draw(); mouseNotes(); allList(); essentials(); if (mode === 'quiz' && quiz && !quiz.done && !quiz.wait) askQ(); });
    return { init: function () { draw(); mouseNotes(); allList(); essentials(); } };
  })();

  /* ---------------------------------------------------------------- help */
  function initHelp() {
    var H = [
      { q: 'I\'m not sure what\'s wrong', t: 'Run a health check', p: ['Open a terminal with {Super+T} and run:'], cmds: ['ujust check-health'], p2: 'It checks updates, disks, space and services. To free up space safely:', cmds2: ['ujust clean-system'] },
      { q: 'An app misbehaves', t: 'Close it and open it again', p: ['Close it with {Super+Q}, then open it from the launcher. Apps update separately from the system, so this is usually all it takes.'] },
      { q: 'Something broke after an update', t: 'Go back one version', p: ['Restart and choose the previous version in the boot menu (hold Shift while the PC starts to see it). Your files are never touched.'], link: ['#safe', 'See how it works'] },
      { q: 'The desktop won\'t start', t: 'Use the spare desktop', p: ['Choose **GNOME** at the login screen. It doesn\'t depend on Hyprland or DMS.'] },
      { q: 'I\'m still stuck', t: 'Ask for help', p: ['Open an issue and say what you see. Include what you tried.'], ext: ['https://github.com/Onitsoga-Labs/oni-blue/issues', 'github.com/Onitsoga-Labs/oni-blue/issues'] }
    ];
    var qbox = $('#helpq'), abox = $('#helpa'), curI = 0;
    function cmd(c) { return '<div class="cmd"><span>' + esc(c) + '</span><button type="button" data-copy="' + esc(c) + '">Copy</button></div>'; }
    function show(i) {
      curI = i;
      var x = H[i];
      $$('button', qbox).forEach(function (b, k) { b.setAttribute('aria-pressed', String(k === i)); });
      var h = '<h3>' + esc(x.t) + '</h3>' + x.p.map(function (p) { return '<p>' + fmt(p) + '</p>'; }).join('');
      if (x.cmds) h += x.cmds.map(cmd).join('');
      if (x.p2) h += '<p style="margin-top:12px">' + fmt(x.p2) + '</p>' + x.cmds2.map(cmd).join('');
      if (x.link) h += '<p><a href="' + x.link[0] + '">' + esc(x.link[1]) + ' →</a></p>';
      if (x.ext) h += '<p><a href="' + x.ext[0] + '">' + esc(x.ext[1]) + '</a></p>';
      abox.innerHTML = h;
      $$('[data-copy]', abox).forEach(function (b) {
        b.addEventListener('click', function () {
          var text = b.getAttribute('data-copy');
          function done() { b.textContent = 'Copied'; setTimeout(function () { b.textContent = 'Copy'; }, 1400); }
          if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(text).then(done, fallback);
          else fallback();
          function fallback() {
            var t = el('textarea'); t.value = text; t.style.position = 'fixed'; t.style.opacity = '0';
            document.body.appendChild(t); t.select();
            try { document.execCommand('copy'); done(); } catch (e) { b.textContent = 'Select and copy'; }
            t.remove();
          }
        });
      });
    }
    H.forEach(function (x, i) {
      var b = el('button', '', esc(x.q)); b.type = 'button';
      b.addEventListener('click', function () { show(i); });
      qbox.appendChild(b);
    });
    REDRAW.push(function () { show(curI); });
    show(0);
  }

  /* --------------------------------------------------------- first steps */
  function initTodo() {
    var T = [
      ['launcher', 'Tap {Super} and open an app from the launcher'],
      ['cheats', 'Press {Super+/} and skim the shortcuts'],
      ['term', 'Open a terminal with {Super+T}, then a second one to see the split'],
      ['flip', 'Flip that split with {Super+J}'],
      ['wall', 'Pick a wallpaper with {Super+W}'],
      ['desk', 'Jump to desktop 2 with {Super+2}, and back with {Super+1}'],
      ['over', 'See everything at once with {Super+Tab}'],
      ['quick', 'Open quick settings with {Super+A}'],
      ['bazaar', 'Get an app you like from **Bazaar**']
    ];
    var ul = $('#todo'), ring = $('#todoring'), count = $('#todocount'), msg = $('#todomsg'), mark = $('#todomark .mark');
    function draw() {
      ul.innerHTML = '';
      T.forEach(function (t) {
        var li = el('li');
        li.innerHTML = '<input type="checkbox" id="todo-' + t[0] + '"' + (S.todo[t[0]] ? ' checked' : '') + '><label for="todo-' + t[0] + '"><span class="box" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12 5 5 9-10"/></svg></span><span class="t">' + fmt(t[1]) + '</span></label>';
        $('input', li).addEventListener('change', function (e) {
          S.todo[t[0]] = e.target.checked; save(); progress(true);
        });
        ul.appendChild(li);
      });
      progress(false);
    }
    function progress(cheer) {
      var n = T.filter(function (t) { return S.todo[t[0]]; }).length;
      ring.style.strokeDashoffset = String(527.8 * (1 - n / T.length));
      count.textContent = n + ' of ' + T.length;
      msg.textContent = n === T.length ? 'All done. Enjoy Oni Blue.' : n ? 'Keep going.' : 'Take your time.';
      if (cheer && n === T.length && !calm()) {
        // The spin-up finish from BRAND.md: ramp up, then land with "now" on top.
        mark.classList.remove('spinup'); void mark.getBoundingClientRect(); mark.classList.add('spinup');
        setTimeout(function () { mark.classList.remove('spinup'); }, 4600);
      }
    }
    $('#todoreset').addEventListener('click', function () { S.todo = {}; save(); draw(); });
    REDRAW.push(draw);
    draw();
  }

  /* ------------------------------------------------- DMS and its plugins */
  function initDMS() {
    var desk = $('#ddesk'), box = $('#dparts'), live = $('#dlive');
    var PARTS = [
      ['bar', 'Bar', null, 'The bar across the top: desktops on the left, the clock in the middle, Wi-Fi, sound and the rest on the right.'],
      ['launcher', 'Launcher', 'Super', 'Tap {Super} for the launcher. Type to find an app, a file or a setting.'],
      ['dock', 'Dock', null, 'The dock at the bottom. The Oni Blue logo at its left end opens the launcher too.'],
      ['notif', 'Notifications', 'Super+N', '{Super+N} shows your notifications.'],
      ['cc', 'Control center', 'Super+A', '{Super+A} opens quick settings: Wi-Fi, Bluetooth, sound, brightness.'],
      ['lock', 'Lock screen', 'Super+L', '{Super+L} locks the screen.'],
      ['settings', 'Settings', 'Super+I', '{Super+I} opens DMS Settings, where almost everything here can be changed.'],
      ['walls', 'Wallpaper picker', 'Super+W', '{Super+W} opens the wallpaper picker.']
    ];
    function show(id) {
      var p = PARTS.filter(function (x) { return x[0] === id; })[0];
      desk.setAttribute('data-part', id);
      $$('button', box).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.id === id)); b.classList.toggle('on', b.dataset.id === id); });
      live.innerHTML = fmt(p[3]);
    }
    function draw() {
      var cur = desk.getAttribute('data-part') || 'bar';
      box.innerHTML = '';
      PARTS.forEach(function (p) {
        var b = el('button', 'ctl', (p[2] ? comboHTML(p[2]) : '') + '<span>' + esc(p[1]) + '</span>');
        b.type = 'button'; b.dataset.id = p[0];
        b.addEventListener('click', function () { show(p[0]); });
        box.appendChild(b);
      });
      show(cur);
    }
    REDRAW.push(draw);
    draw();

    // Wisp
    var wisp = $('#wisp'), wt = [], wctl = $('#wispctl');
    function play(name, combo, slow) {
      wt.forEach(clearTimeout); wt = [];
      wisp.classList.remove('show');
      $('.wtxt', wisp).textContent = 'Opening ' + name;
      $('.wkeys', wisp).innerHTML = splitCombo(combo).map(function (k) { return '<kbd>' + esc(keyLabel(k)) + '</kbd>'; }).join('');
      void wisp.offsetWidth;
      wisp.classList.add('show');
      // It says the same thing until the window shows up, then fades away
      wt.push(setTimeout(function () { wisp.classList.remove('show'); }, slow ? (calm() ? 2000 : 4500) : (calm() ? 700 : 1100)));
    }
    function wdraw() {
      wctl.innerHTML = '';
      [['Super+T', 'Terminal', false], ['Super+E', 'Files', false], ['Super+B', 'Browser picker', false], ['Super+T', 'A slow app', true]].forEach(function (w) {
        var b = el('button', 'ctl', comboHTML(w[0]) + '<span>' + esc(w[1]) + '</span>'); b.type = 'button';
        b.addEventListener('click', function () { play(w[2] ? 'Terminal' : w[1], w[0], w[2]); });
        wctl.appendChild(b);
      });
    }
    REDRAW.push(wdraw);
    wdraw();

    // Plugin cards
    var PL = [
      ['Window transparency', 'Solid windows, or see-through at your DMS Window opacity, from a button in the bar.', 'glass'],
      ['Light or dark', 'Switches DMS between light and dark mode, from a button in the bar.', 'light'],
      ['Title bars', 'Auto per window, with On or Off per app. See the title bar chapter.', 'bars'],
      ['Wisp', 'Says what\'s opening when you press a shortcut. Oni Blue\'s own.', 'wisp'],
      ['Color picker', 'Pick any color on the screen with {Super+Shift+C}, like PowerToys.', 'color'],
      ['Emoji', 'Press {Super+.}, search by name, and Enter types it and copies it.', 'emoji'],
      ['UPS monitor', 'Shows a battery backup (UPS) in the bar. Hidden until one is set up.', 'ups']
    ];
    var grid = $('#plugins');
    function pdraw() {
      grid.innerHTML = '';
      PL.forEach(function (x) {
        var c = el('article', 'plug');
        var pv = '';
        if (x[2] === 'glass') pv = '<span class="blob"></span><span class="blob"></span><button type="button" class="glasswin" aria-label="Switch between frosted and solid"></button>';
        else if (x[2] === 'light') pv = '<span class="ups"><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>Next to the weather</span>';
        else if (x[2] === 'bars') pv = '<a class="ctl" href="#titlebars">See title bars →</a>';
        else if (x[2] === 'wisp') pv = '<span class="wisp show" style="transform:scale(.85)"><span class="wdot"></span><span class="wtxt">Opening Files</span></span>';
        else if (x[2] === 'color') pv = '<span class="sws"><button type="button" style="background:#4F8DF5" data-hex="#4F8DF5" aria-label="Pick #4F8DF5"></button><button type="button" style="background:#F3ECE0" data-hex="#F3ECE0" aria-label="Pick #F3ECE0"></button><button type="button" style="background:#2B5FD0" data-hex="#2B5FD0" aria-label="Pick #2B5FD0"></button></span><span class="hex" aria-live="polite">#4F8DF5</span>';
        else if (x[2] === 'emoji') pv = '<span class="emo"><input type="search" aria-label="Search emoji by name" placeholder="Try: fire, moon, heart"><div aria-live="polite"></div></span>';
        else pv = '<span class="ups"><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" aria-hidden="true"><rect x="6" y="3" width="12" height="18" rx="2"/><path d="M12 7 9 12h6l-3 5"/></svg>Set up with <code>oni-setup-ups</code></span>';
        c.innerHTML = '<div class="pv">' + pv + '</div><h4>' + esc(x[0]) + '</h4><p>' + fmt(x[1]) + '</p>';
        grid.appendChild(c);
        var gw = $('.glasswin', c);
        if (gw) gw.addEventListener('click', function () { gw.classList.toggle('solid'); });
        $$('[data-hex]', c).forEach(function (b) { b.addEventListener('click', function () { $('.hex', c).textContent = b.dataset.hex; }); });
        var inp = $('.emo input', c);
        if (inp) {
          var EM = [['fire', '🔥'], ['blue heart', '💙'], ['moon', '🌙'], ['sparkles', '✨'], ['star', '⭐'], ['rocket', '🚀'], ['wave', '👋'], ['heart', '❤️'], ['thumbs up', '👍'], ['comet', '☄️']];
          var out = $('.emo div', c);
          var upd = function () {
            var q = inp.value.trim().toLowerCase();
            out.textContent = EM.filter(function (e) { return !q || e[0].indexOf(q) >= 0; }).slice(0, 6).map(function (e) { return e[1]; }).join(' ');
          };
          inp.addEventListener('input', upd); upd();
        }
      });
    }
    REDRAW.push(pdraw);
    pdraw();
  }

  /* -------------------------------------------------------- charge limit */
  function initBattery() {
    var batt = $('#batt'), num = $('#battnum'), state = $('#battstate'), range = $('#limit'), out = $('#limitout');
    var scale = $('#scale'), plug = $('#plugbtn'), panel = $('#battpanel'), toast = $('#toast');
    var level = 42, limit = 80, applied = 80, plugged = false, unsupported = false, timer = null;
    function shown() {
      if (scale.checked && !unsupported) return Math.min(100, Math.round(level / applied * 100));
      return Math.round(level);
    }
    function draw() {
      var cap = unsupported ? 100 : applied;
      batt.style.setProperty('--level', level);
      batt.style.setProperty('--limit', applied);
      batt.classList.toggle('off', unsupported);
      batt.classList.toggle('charging', plugged && level < cap);
      num.textContent = shown() + '%';
      batt.setAttribute('aria-label', 'Battery at ' + Math.round(level) + ' percent');
      if (!plugged) state.innerHTML = 'On battery.' + (level < 20 ? ' Running low: plug it in.' : '');
      else if (level < cap) state.innerHTML = '<b>Charging</b> to ' + cap + '%…';
      else if (unsupported) state.innerHTML = '<b>Full at 100%.</b> No limit on this laptop.';
      else if (level > cap) state.innerHTML = '<b>Not charging.</b> It\'s above the ' + cap + '% limit, so it stays at ' + Math.round(level) + '%. It only goes down as you use it on battery.';
      else state.innerHTML = '<b>Holding at ' + cap + '%.</b> Plugged in, not charging. The battery rests.';
    }
    function run() {
      clearInterval(timer);
      timer = setInterval(function () {
        var cap = unsupported ? 100 : applied;
        if (plugged) { if (level < cap) level = Math.min(cap, level + 1); }   // above the limit: holds, never drains
        else level = Math.max(8, level - 0.5);
        draw();
      }, calm() ? 400 : 90);
    }
    plug.addEventListener('click', function () {
      plugged = !plugged;
      plug.setAttribute('aria-pressed', String(plugged));
      plug.classList.toggle('on', plugged);
      $('span', plug).textContent = plugged ? 'Unplug' : 'Plug in';
      run(); draw();
    });
    range.addEventListener('input', function () {
      limit = Number(range.value); out.textContent = limit + '%';
    });
    scale.addEventListener('change', function () {
      $('#scalehint').textContent = scale.checked ? 'On: a battery held at the limit reads as 100%.' : 'Off: the bar shows the real level.';
      draw();
    });
    $('#applybtn').addEventListener('click', function () {
      applied = limit;   // a battery above the new limit stays where it is
      draw();
      toast.innerHTML = '<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="color:var(--accent)"><path d="m5 12 5 5 9-10"/></svg>Charge limit applied';
      toast.classList.add('show');
      setTimeout(function () { toast.classList.remove('show'); }, 2600);
    });
    $('#unsupbtn').addEventListener('click', function () {
      unsupported = !unsupported;
      var b = $('#unsupbtn');
      b.setAttribute('aria-pressed', String(unsupported)); b.classList.toggle('on', unsupported);
      $('span', b).textContent = unsupported ? 'Back to a laptop with support' : 'Try a laptop without support';
      $('#unsup').hidden = !unsupported;
      panel.classList.toggle('dim', unsupported);
      draw();
    });
    draw(); run();
  }

  /* ------------------------------------------------------ browser picker */
  function initBrowser() {
    var msgs = $('#bpmsgs'), picker = $('#picker'), cards = $('#pcards'), plink = $('#plink'), live = $('#bplive'), desk = $('#bpdesk');
    // Example profiles: yours show your own names, colors and photos.
    var PROF = [
      { n: 'Work', b: 'Helium', c: '#4F8DF5' },
      { n: 'Personal', b: 'Helium', c: '#F3ECE0' },
      { n: 'School', b: 'Firefox', c: '#8E9DBF' }
    ];
    var MSG = [
      ['Sam', 'Here\'s the plan for Monday: ', 'docs.example.com/plan'],
      ['Mum', 'The recipe I told you about: ', 'recipes.example.org/dumplings'],
      ['Class group', 'Homework is up: ', 'school.example.edu/week-3']
    ];
    var remember = {}, pending = null, rememberNext = false, opened = null;
    MSG.forEach(function (m) {
      var d = el('div', 'msg', '<small>' + esc(m[0]) + '</small>' + esc(m[1]));
      var a = el('button', '', esc(m[2])); a.type = 'button';
      a.addEventListener('click', function () { ask(m[2]); });
      d.appendChild(a); msgs.appendChild(d);
    });
    function host(u) { return u.split('/')[0]; }
    function ask(url) {
      if (url && remember[host(url)] != null) { openIn(remember[host(url)], url, false, true); return; }
      pending = url;
      plink.textContent = url ? 'Open ' + url : 'New window';
      cards.innerHTML = '';
      PROF.forEach(function (p, i) {
        var c = el('div', 'pcard');
        c.style.setProperty('--pc', p.c);
        c.innerHTML = '<span class="num">' + (i + 1) + '</span><span class="ph" aria-hidden="true">' + p.n.charAt(0) + '</span><span>' + esc(p.n) + '</span><small>' + esc(p.b) + '</small>';
        var main = el('button', 'pcard-open', url ? 'Open link' : 'New window');
        main.type = 'button'; main.className = 'pgo';
        main.addEventListener('click', function () { openIn(i, pending, false); });
        var pr = el('button', 'priv', 'Private'); pr.type = 'button';
        pr.addEventListener('click', function () { openIn(i, pending, true); });
        c.appendChild(main); c.appendChild(pr);
        cards.appendChild(c);
      });
      picker.classList.add('open');
      $('.pgo', cards).focus({ preventScroll: true });
      live.innerHTML = url ? 'The picker asks which profile. Click a card, or press <kbd>1</kbd> to <kbd>3</kbd>.' : comboHTML('Super+B') + ' opens a profile without a link.';
    }
    function openIn(i, url, priv, auto) {
      var p = PROF[i];
      picker.classList.remove('open');
      if (opened) opened.remove();
      opened = el('div', 'opened', '<div class="bar"><i></i>' + esc(p.n) + (priv ? ' · private' : '') + '</div><div class="url">' + esc(url || 'New tab') + '</div><div class="lines"><i></i><i style="width:70%"></i><i style="width:85%"></i></div>');
      opened.style.setProperty('--pc', p.c);
      desk.appendChild(opened);
      if (url && rememberNext && !priv) { remember[host(url)] = i; }
      live.innerHTML = auto ? '<b>Remembered:</b> ' + esc(host(url)) + ' opened straight in ' + esc(p.n) + ', no question.' :
        'Opened ' + (url ? esc(url) : 'a new window') + ' in <b>' + esc(p.n) + '</b>' + (priv ? ', in a private window' : '') + '.' + (url && rememberNext && !priv ? ' It will always open there now.' : '');
      rememberNext = false; syncRem();
      pending = null;
    }
    function syncRem() { var r = $('#bpremember'); r.setAttribute('aria-pressed', String(rememberNext)); r.classList.toggle('on', rememberNext); }
    $('#bpremember').addEventListener('click', function () {
      rememberNext = !rememberNext; syncRem();
      live.innerHTML = rememberNext ? 'The next site you open will always go to the profile you pick. Click a link.' : 'Not remembering.';
    });
    $('#bpsuper').addEventListener('click', function () { ask(null); });
    $('#bpreset').addEventListener('click', function () {
      remember = {}; rememberNext = false; syncRem(); picker.classList.remove('open');
      if (opened) { opened.remove(); opened = null; }
      live.textContent = 'Forgotten. Every link asks again.';
    });
    picker.addEventListener('keydown', function (e) {
      var m = /^Digit([1-3])$/.exec(e.code);
      if (m) { e.preventDefault(); openIn(Number(m[1]) - 1, pending, e.shiftKey); }
      else if (e.key === 'r' || e.key === 'R') { e.preventDefault(); rememberNext = !rememberNext; syncRem(); live.innerHTML = rememberNext ? '<kbd>R</kbd>: this site will remember the profile you pick.' : 'Not remembering.'; }
      else if (e.key === 's' || e.key === 'S') { e.preventDefault(); live.innerHTML = 'On your desktop, <kbd>S</kbd> (or the gear) opens the picker\'s settings: when links ask, a default profile, <b>Never ask</b> and more.'; }
      else if (e.key === 'Escape') { picker.classList.remove('open'); live.textContent = 'Cancelled. Nothing opened.'; }
    });
  }

  /* --------------------------------------------------------- default apps */
  function initOpens() {
    var I = {
      img: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="2"/><path d="m21 16-5-5-9 9"/>',
      music: '<path d="M9 18V5l11-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="17" cy="16" r="3"/>',
      video: '<rect x="3" y="5" width="14" height="14" rx="2"/><path d="m17 10 4-2v8l-4-2"/>',
      text: '<path d="M6 3h9l4 4v14H6z"/><path d="M9 12h7M9 16h5"/>',
      zip: '<path d="M6 3h12v18H6z"/><path d="M12 3v2M12 7v2M12 11v2M11 15h2v3h-2z"/>',
      pdf: '<path d="M6 3h9l4 4v14H6z"/><path d="M9 14h2a1.5 1.5 0 0 0 0-3H9v5"/>',
      link: '<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
      folder: '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
    };
    function ic(k) { return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + I[k] + '</svg>'; }
    // The welcome app tells the page what this computer really uses (window.oniDefaults).
    // On the web, or before it knows, the examples name Oni Blue's own apps and no browser.
    var D = window.oniDefaults || {};
    function app(k, ours) { return D[k] || ours; }
    var browsers = D.browsers || [];
    var F = [
      ['photo.jpg', 'img', app('img', 'Loupe'), 'Images open in ' + app('img', 'Loupe') + '.'],
      ['song.mp3', 'music', app('music', 'Celluloid'), 'Music plays in ' + app('music', 'Celluloid') + '.'],
      ['clip.mp4', 'video', app('video', 'Celluloid'), 'Videos play in ' + app('video', 'Celluloid') + '.'],
      ['notes.txt', 'text', app('text', 'Text Editor'), 'Text files open in ' + app('text', 'Text Editor') + '.'],
      ['photos.zip', 'zip', app('zip', 'File Roller'), 'Archives open in ' + app('zip', 'File Roller') + '.'],
      D.pdf ? ['manual.pdf', 'pdf', D.pdf, 'PDFs open in ' + D.pdf + '. Pick another in DMS Settings → Default apps → PDF reader.']
            : ['manual.pdf', 'pdf', 'PDF Viewer', 'PDFs open in PDF Viewer. Pick another in DMS Settings → Default apps → PDF reader.'],
      browsers.length ? ['a web link', 'link', browsers.length === 1 ? browsers[0] : 'The browser picker',
                         'Web pages open in ' + browsers.join(', ') + ', through the browser picker when you have more than one browser or profile.']
                      : ['a web link', 'link', 'Your browser', 'Web pages open in your browser, through the browser picker. No browser yet? Get one from Bazaar, the app store.'],
      ['Documents', 'folder', app('folder', 'Files'), 'Folders open in ' + app('folder', 'Files') + '.']
    ];
    var box = $('#files'), out = $('#opener');
    function pick(i) {
      var f = F[i];
      $$('.file', box).forEach(function (b, k) { b.setAttribute('aria-pressed', String(k === i)); });
      out.innerHTML = '<div class="app"><i>' + ic(f[1]) + '</i><div><p style="font:600 .8rem var(--mono);margin-bottom:2px">' + esc(f[0]) + ' opens in</p><h3>' + esc(f[2]) + '</h3></div></div><p>' + esc(f[3]) + '</p>';
    }
    F.forEach(function (f, i) {
      var b = el('button', 'file', ic(f[1]) + '<span>' + esc(f[0]) + '</span>'); b.type = 'button';
      b.addEventListener('click', function () { pick(i); });
      box.appendChild(b);
    });
    pick(0);
  }

  /* ----------------------------------------------------------------- go */
  initHero();
  applyOrder();
  if (S.path) {
    $$('#paths .path').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.path === S.path)); });
    $('#pathbtn').hidden = false;
    $('#pathlabel').textContent = 'From ' + PATHNAME[S.path];
  }
  renderCombos(document);
  initPieces();
  FROM.init();
  TILE.init();
  initTitlebars();
  COLORS.init();
  WS.init();
  initSafe();
  initApps();
  KB.init();
  initHelp();
  initTodo();
  initDMS();
  initBattery();
  initBrowser();
  initOpens();
  initObservers();
  tickClocks();
  setInterval(tickClocks, 30000);
})();
