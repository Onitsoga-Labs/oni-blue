/* Welcome to Oni Blue: the interactive guide.
   Plain script, no network, no modules: it runs from file:// in Helium.
   Shortcuts come from /etc/skel/.config/hypr/dms/binds.lua (the shipped defaults).
   Words come from docs/GUIDE.md. Progress is kept in localStorage only. */
(function () {
  'use strict';

  /* ------------------------------------------------------------------ basics */
  var STORE = 'oni-guide-v1';
  function load() {
    try { var v = JSON.parse(localStorage.getItem(STORE)); return v && typeof v === 'object' && !Array.isArray(v) ? v : {}; } catch (e) { return {}; }
  }
  var S = load();
  S.seen = S.seen || {};
  S.todo = S.todo || {};
  S.quizBest = S.quizBest || 0;
  S.comfort = S.comfort || {};   // chapter: 'yes' (comfortable) or 'no' (come back later)
  S.fromKnow = S.fromKnow || {}; // ticks that came from "I know it", not from a check
  S.know = S.know || {};         // what you said you've heard of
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
  // A Phosphor icon (duotone) from the sprite at the top of index.html
  function ph(name, cls) { return '<svg class="ph' + (cls ? ' ' + cls : '') + '" aria-hidden="true"><use href="#ph-' + name + '"/></svg>'; }
  function el(tag, cls, html) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (html != null) e.innerHTML = html;
    return e;
  }
  function later(fn, ms) { return setTimeout(fn, calm() ? 0 : ms); }

  /* ------------------------------------------------------------ key chips */
  var LABEL = { Left: '←', Right: '→', Up: '↑', Down: '↓', Space: 'Space', Esc: 'Esc', Del: 'Del', Print: 'Print' };
  function keyLabel(k) { return LABEL[k] || k; }
  // The Super key is drawn as the key you press: the Windows logo, ⌘ Command, or both
  // (S.superKey, asked on the Super key slide; until then it follows where you come from).
  function superKind() { return S.superKey || (S.path === 'mac' ? 'cmd' : 'win'); }
  function superIcons() {
    var k = superKind();
    return k === 'cmd' ? ph('command') : k === 'both' ? ph('windows-logo') + '<i class="sl" aria-hidden="true">/</i>' + ph('command') : ph('windows-logo');
  }
  function superName() {
    var k = superKind();
    return k === 'cmd' ? 'the ⌘ Command key' : k === 'both' ? 'the Windows key or ⌘ Command' : 'the Windows key';
  }
  function superCap() {
    return '<kbd class="sk" data-tip="Super: ' + superName() + '"><span class="sr-only">Super</span>' + superIcons() + '</kbd>';
  }
  // Every "Super" in the words on screen becomes that key too (not "Super key", which names it)
  var SUPER_WORD = /\bSuper\b(?!\s*key)/;
  function superize(root) {
    var w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, { acceptNode: function (t) {
      if (!SUPER_WORD.test(t.nodeValue)) return NodeFilter.FILTER_REJECT;
      var p = t.parentElement;
      return !p || p.closest('kbd, code, pre, script, style, textarea, input, svg, .sr-only, .nosk, .tooltip') ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT;
    } });
    var list = [];
    while (w.nextNode()) list.push(w.currentNode);
    list.forEach(function (t) {
      var parts = t.nodeValue.split(/\bSuper\b(?!\s*key)/g), tpl = document.createElement('template');
      tpl.innerHTML = parts.map(function (p) { return esc(p); }).join(superCap());
      t.parentNode.replaceChild(tpl.content, t);
    });
  }
  function paintSuper() {
    $$('kbd.sk').forEach(function (k) { k.outerHTML = superCap(); });
  }
  function splitCombo(c) {
    // "Super+," and "Super+." keep their punctuation key; "+" is only ever a joiner.
    return c.split('+').filter(function (p) { return p !== ''; });
  }
  function comboHTML(c) {
    return '<span class="combo">' + splitCombo(c).map(function (k) {
      return k === 'Super' ? superCap() : '<kbd>' + esc(keyLabel(k)) + '</kbd>';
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
    $$('[data-superkey]', root).forEach(function (n) { n.outerHTML = superCap(); });
    paintSuper();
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
    ['System', 'Super+Shift+T', 'Title bars', 'Choose which apps get a title bar'],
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

  /* ----------------------------------------------------- where you come from */
  var REDRAW = []; // things that print key names or comparisons, redrawn when the path changes
  var PATHNAME = { windows: 'Windows', mac: 'a Mac', linux: 'another Linux', 'new': 'a fresh start' };
  function curPath() { return S.path || 'new'; }
  // Lines that only make sense for one path carry data-for="windows mac …"
  function showFor() {
    var p = curPath();
    document.documentElement.setAttribute('data-path', p);
    $$('[data-for]').forEach(function (e) { e.hidden = e.getAttribute('data-for').split(' ').indexOf(p) < 0; });
  }
  // The bar shows just the logo of where you come from, so the chapter names keep their room
  var PICON = { windows: 'windows-logo', mac: 'apple-logo', linux: 'linux-logo', 'new': 'sparkle' };
  function pathButton(p) {
    var pb = $('#pathbtn');
    pb.hidden = false;
    pb.classList.add('icon');
    $('use', pb).setAttribute('href', '#ph-' + PICON[p]);
    $('#pathlabel').textContent = 'From ' + PATHNAME[p];
    pb.title = 'Coming from ' + PATHNAME[p] + '. Click to change';
    pb.setAttribute('aria-label', 'Coming from ' + PATHNAME[p] + '. Change');
  }
  function setPath(p) {
    S.path = p; delete S.superKey; save();
    $$('#paths .path').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.path === p)); });
    showFor();
    renderCombos(document);
    pathButton(p);
    if (p !== 'new') FROM.show(p);
    REDRAW.forEach(function (f) { f(); });
  }

  /* --------------------------------------------------------------- marks */
  function initMarks() {
    // The hover flick from BRAND.md: a quick 120° turn with a small overshoot.
    $$('.mark').forEach(function (m) {
      var f = $('.flick', m);
      if (!f) return;
      var turns = 0;
      var host = m.closest('button, a, .promise') || m;
      function flick() { turns++; f.style.transform = 'rotate(' + turns * 120 + 'deg)'; }
      host.addEventListener('mouseenter', flick);
      host.addEventListener('click', flick);
    });
    function themeTip() {
      var light = document.documentElement.getAttribute('data-theme') === 'light';
      TIP.set($('#themebtn'), light ? 'Dark mode' : 'Light mode');
    }
    setTimeout(themeTip, 0);
    $('#themebtn').addEventListener('click', function () {
      var t = document.documentElement.getAttribute('data-theme') === 'light' ? 'dark' : 'light';
      document.documentElement.setAttribute('data-theme', t);
      themeTip();
      var tb = $('#themebtn'); tb.classList.remove('spun'); void tb.offsetWidth; tb.classList.add('spun');
      S.theme = t; save();
      SKY.redraw();
      COLORS.follow();
    });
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
    return '<div class="wbody page"><i></i><b></b><i></i><i></i><i></i></div>';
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
            render(true);   // the windows only: rebuilding the gutters would drop the one in hand
            if (n.dir === 'h') g.style.left = (r.x + r.w * n.ratio) + '%'; else g.style.top = (r.y + r.h * n.ratio) + '%';
          }
          track(mv, function () {
            desk.classList.remove('resizing'); drawGutters();
            say('Resized. On your desktop, drag any edge between windows the same way.');
          });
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
    function render(keepGutters) {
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
      if (!keepGutters) drawGutters();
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

    return { init: function () { drawCtl(); reset(); } };
  })();

  /* ---------------------------------------------------------- the pieces */
  // like: what each piece compares to, for where you come from. go: the slide that explains it.
  var PIECES = [
    { id: 'oni', ico: 'planet', name: 'Oni Blue', sub: 'The whole thing', go: 'what', what: 'The whole operating system: everything below, set up to work together.',
      like: { windows: 'Windows as a whole', mac: 'macOS as a whole', linux: 'A distro: Fedora Silverblue with Hyprland and DMS, set up for you', 'new': 'iOS or Android on a phone' } },
    { id: 'hyprland', ico: 'squares-four', name: 'Hyprland', sub: 'Places your windows', go: 'hypr', what: 'It draws your windows, tiles them as you open them and animates them. It also runs your desktops: up to ten, one key away.',
      like: { windows: 'The part of Windows that moves and snaps windows', mac: 'The part of macOS that moves windows, plus Spaces', linux: 'A tiling Wayland compositor, like sway, with animations', 'new': 'Split-screen on a tablet, done for you' } },
    { id: 'dms', ico: 'app-window', name: 'DMS', sub: 'Everything around your windows', go: 'dms', what: 'Dux Modular Shell: the bar, launcher, dock, notifications, quick settings, lock screen and settings. Built with Quickshell. Plugins add more.',
      like: { windows: 'The taskbar, Start menu, Action Center and lock screen together', mac: 'The menu bar, Dock, Spotlight and Control Center together', linux: 'A full shell in one: bar, launcher, notifications and settings, written for Quickshell', 'new': 'The home screen, the status bar and the pull-down settings on a phone' } },
    { id: 'fedora', ico: 'shield-check', name: 'Fedora Silverblue', sub: 'The foundation', go: 'silverblue', what: 'The Linux system underneath: the drivers and the core programs. It updates in one piece and keeps the version before.',
      like: { windows: 'The part of Windows you never see, with System Restore built in', mac: 'The part of macOS you never see, sealed so apps can\'t change it', linux: 'Fedora, image-based with rpm-ostree. Flatpaks for apps, toolbox or brew for the rest', 'new': 'The engine under the hood' } }
  ];
  function initPieces() {
    // Pointing at a piece (in the list or in the picture) shows it; clicking keeps it.
    // Moving away goes back to the one you kept. Nothing changes size, so the eye can
    // follow what lights up.
    var stage = $('#stage'), list = $('#layers'), info = $('#layerinfo'), cur = 'oni', kept = 'oni';
    function pick(id) {
      if (id === cur && info.firstChild) return;
      var p = PIECES.filter(function (x) { return x.id === id; })[0];
      cur = id;
      stage.setAttribute('data-sel', id);
      $$('.layer', list).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.id === id)); });
      var lk = p.like[curPath()];
      info.innerHTML = '<h3>' + esc(p.name) + '</h3><p>' + esc(p.what) + '</p><p class="like"><span>' + (curPath() === 'new' ? 'Think of…' : 'Like…') + '</span> ' + esc(lk) + '</p>' +
        '<button class="ctl meet" type="button" data-go="' + p.go + '">' + (p.id === 'oni' ? 'What it is' : 'Meet ' + esc(p.name)) + ph('arrow-right') + '</button>';
    }
    function keep(id) { kept = id; pick(id); }
    PIECES.forEach(function (p) {
      var b = el('button', 'layer', '<span class="lic" aria-hidden="true">' + ph(p.ico) + '</span><span><b>' + esc(p.name) + '</b><br><small>' + esc(p.sub) + '</small></span>' + ph('caret-right', 'chev'));
      b.type = 'button'; b.dataset.id = p.id;
      b.addEventListener('click', function () { keep(p.id); });
      b.addEventListener('mouseenter', function () { pick(p.id); });
      b.addEventListener('focus', function () { keep(p.id); });
      list.appendChild(b);
    });
    list.addEventListener('mouseleave', function () { pick(kept); });
    // The picture: the wall is Fedora Silverblue, the windows Hyprland, the bar, dock
    // and notification DMS
    function partOf(t) {
      if (!t.closest) return null;
      if (t.closest('.p-dms .dbar, .p-dms .notif, .p-dms .ddock')) return 'dms';
      if (t.closest('.p-hypr .win')) return 'hyprland';
      if (t.closest('.p-base')) return 'fedora';
      return null;
    }
    stage.addEventListener('mouseover', function (e) { var id = partOf(e.target); if (id) pick(id); });
    stage.addEventListener('mouseleave', function () { pick(kept); });
    stage.addEventListener('click', function (e) { var id = partOf(e.target); if (id) keep(id); });
    var ab = $('#apartbtn');
    ab.addEventListener('click', function () {
      var on = !stage.classList.contains('apart');
      stage.classList.toggle('apart', on);
      ab.setAttribute('aria-pressed', String(on));
      ab.classList.toggle('on', on);
      label(on);
    });
    function label(on) {
      ab.dataset.ico = '-';
      ab.innerHTML = ph(on ? 'stack-simple' : 'stack', 'deco') + (on ? 'Put it back together' : 'Take it apart');
    }
    label(true);
    REDRAW.push(function () { info.innerHTML = ''; pick(cur); });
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
      lede: 'On a Mac keyboard, ⌘ is your Super key. Search for the thing you reach for.',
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
    ['The terminal is Ghostty', '{Super+T} opens it.']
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
      $$('#s-where .tab').forEach(function (t) {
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
          '<svg class="ph arrow" aria-hidden="true"><use href="#ph-arrow-right"/></svg>' +
          '<span class="to">' + fmt(r[1]) + '</span></div>';
      });
      if (!rows.length) h += '<p class="empty">Nothing matches. Try “settings”, “files” or “screenshot”. Or press ' + comboHTML('Super+/') + ' on your desktop for every shortcut.</p>';
      h += '</div><div class="after">';
      d.after.forEach(function (a) {
        h += '<div class="callout"><svg class="ph" aria-hidden="true"><use href="#ph-info"/></svg><p><b>' + esc(a[0]) + '.</b> ' + fmt(a[1]) + '</p></div>';
      });
      panel.innerHTML = h + '</div>';
    }
    function drawLinux() {
      var h = '<div class="split"><div><div class="term-toy"><div class="tt-bar"><i></i><i></i><i></i><span>fish · a demo terminal that explains, never runs</span></div>' +
        '<div class="tt-out" id="ttout" aria-live="polite"><p class="c"># Type a command you\'d use on another distro. Type help for ideas.</p></div>' +
        '<form id="ttform" autocomplete="off"><span class="p">❯</span><label class="sr-only" for="ttin">Command</label><input id="ttin" spellcheck="false" placeholder="rpm-ostree status"></form></div>' +
        '<div class="chips" id="ttchips"></div></div><div class="notes">';
      LINUX.forEach(function (c) {
        h += '<div class="note"><span class="ni"><svg class="ph" aria-hidden="true"><use href="#ph-terminal-window"/></svg></span><div><b>' + fmt(c[0]) + '</b><p>' + fmt(c[1]) + '</p></div></div>';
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
    $$('#s-where .tab').forEach(function (t) {
      t.addEventListener('click', function () { show(t.dataset.from); });
      t.addEventListener('keydown', function (e) {
        if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return;
        var tabs = $$('#s-where .tab'), i = tabs.indexOf(t);
        var n = tabs[(i + (e.key === 'ArrowRight' ? 1 : tabs.length - 1)) % tabs.length];
        n.focus(); show(n.dataset.from);
      });
    });
    q.addEventListener('input', function () { if (cur !== 'linux') draw(); });
    return { show: show, init: function () { show(S.path && S.path !== 'new' ? S.path : 'windows'); } };
  })();

  /* ---------------------------------------------------------- title bars */
  // The real way: Super+Shift+T (or Title bars in the launcher) opens DMS's Title bars
  // panel; pick Auto, On or Off next to the app; the window shows it when it opens again.
  function initTitlebars() {
    var W = [
      { id: 'helium', name: 'Helium', cls: 'net.imput.helium', own: true, asks: false, def: 'auto', body: 'lines',
        say: { auto: 'Auto: Helium draws its own bar with tabs, so it gets nothing extra.', on: 'On: a second bar on top of Helium\'s own. That\'s why Auto is the default.', off: 'Off: the same as Auto here, because Helium brings its own bar.' } },
      { id: 'ghostty', name: 'Ghostty', cls: 'com.mitchellh.ghostty', own: false, asks: false, def: 'on', body: 'term',
        say: { auto: 'Auto: Ghostty draws no bar and doesn\'t ask for one, so it gets none.', on: 'On: the slim bar with maximize and close. Ghostty starts this way.', off: 'Off: no bar at all. Close it with Super+Q.' } },
      { id: 'keepass', name: 'KeePassXC', cls: 'org.keepassxc.KeePassXC', own: false, asks: true, def: 'auto', body: 'grid',
        say: { auto: 'Auto: KeePassXC asks the desktop for a bar, so it gets ours.', on: 'On: the same slim bar, always.', off: 'Off: no bar, even though it asks for one.' } }
    ];
    var desk = $('#tbdesk'), wins = $('#tbwins'), panel = $('#tbpanel'), launch = $('#tblaunch'), live = $('#tblive'), steps = $('#tbsteps');
    var mode = {}, shown = {}, open = false, typing = null, step = 0, pend = []; // pend: timers Start over cancels
    W.forEach(function (w) { mode[w.id] = w.def; shown[w.id] = w.def; });
    function hasBar(w, m) { return m === 'on' || (m === 'auto' && w.asks); }
    function reach(n) {
      step = Math.max(step, n);
      $$('li', steps).forEach(function (li) {
        var k = Number(li.dataset.step);
        li.classList.toggle('done', k <= step);
        li.classList.toggle('now', k === step + 1);
      });
    }
    function say(t) { live.innerHTML = t; }

    // The windows on the desktop: Helium on the left, Ghostty and KeePassXC on the right
    W.forEach(function (w) {
      var d = el('div', 'tbw tbw-' + w.id);
      d.dataset.id = w.id;
      d.innerHTML = '<div class="tb-win"><div class="tb-bar"><span>' + esc(w.name) + '</span><span class="btns" aria-hidden="true"><i></i><i></i><i></i></span></div>' +
        (w.own ? '<div class="tb-own"><span class="tabchip">New tab</span><span class="tabchip" style="opacity:.6">Docs</span><span class="sp"></span><span class="wb"><i></i><i></i><i></i></span></div>' : '') +
        (w.body === 'term' ? '<div class="tb-body term"><p><span>❯</span> ls</p><p>Documents  Pictures</p></div>' : w.body === 'grid' ? '<div class="tb-body tbfiles"><i></i><i></i><i></i><i></i><i></i><i></i></div>' : '<div class="tb-body"><i></i><i></i><i></i></div>') +
        '<div class="tb-double">Two title bars</div></div>' +
        '<button type="button" class="tbre" tabindex="-1">' + ph('arrows-clockwise') + '<span>Open ' + esc(w.name) + ' again</span></button>';
      wins.appendChild(d);
      $('.tbre', d).addEventListener('click', function () { reopen(w); });
    });
    function paintWin(w) {
      var d = $('.tbw-' + w.id, wins), m = shown[w.id], bar = hasBar(w, m);
      var tw = $('.tb-win', d);
      tw.classList.toggle('nobar', !bar);
      tw.classList.toggle('double', bar && w.own);
      var pending = mode[w.id] !== shown[w.id];
      d.classList.toggle('pending', pending);
      $('.tbre', d).tabIndex = pending ? 0 : -1;
      // the button says what reopening will do
      var next = hasBar(w, mode[w.id]);
      $('.tbre span', d).textContent = 'Open ' + w.name + ' again' +
        (next && !bar ? (w.own ? ' to add a second bar' : ' to add its bar') : !next && bar ? ' to drop its bar' : '');
    }
    function reopen(w) {
      var d = $('.tbw-' + w.id, wins);
      d.classList.add('closing');
      pend.push(later(function () {
        shown[w.id] = mode[w.id];
        paintWin(w);
        d.classList.remove('closing'); d.classList.add('opening');
        later(function () { d.classList.remove('opening'); }, 420);
        reach(3);
        say('<b>' + esc(w.name) + '</b> opened again. ' + esc(w.say[shown[w.id]]));
        if (step >= 3) burst($('.tb-win', d), 12);
      }, 320));
    }

    // The panel: the same rows as DMS's Title bars tab
    function drawPanel() {
      // The DMS dash, open on its Title bars tab: the tab strip, then cards
      panel.innerHTML = '<div class="tbp-tabs" aria-hidden="true"><span>' + ph('squares-four') + 'Overview</span><span>' + ph('music-notes') + 'Media</span><span>' + ph('sun') + 'Weather</span><span class="on">' + ph('app-window') + 'Title bars</span></div>' +
        '<div class="tbp-head"><b>Title bars</b><small>Each choice is saved for that app. Reopen a window to see it.</small></div>' +
        '<div class="tbp-card tbp-all"><span><b>All title bars</b><small>Apps you set one by one stay as you set them.</small></span><span class="tbp-chips"><button type="button" class="on" tabindex="-1">On</button><button type="button" tabindex="-1">Off</button></span></div>' +
        '<div class="tbp-card tbp-wins"><b class="tbp-sec">Open windows</b>' +
        W.map(function (w) {
          return '<div class="tbp-row" data-id="' + w.id + '"><span class="tbp-name"><b>' + esc(w.name) + '</b><small>' + esc(w.cls) + '</small></span><span class="tbp-chips">' +
            ['auto', 'on', 'off'].map(function (m) { return '<button type="button" data-m="' + m + '" aria-pressed="' + (mode[w.id] === m) + '">' + m.charAt(0).toUpperCase() + m.slice(1) + '</button>'; }).join('') +
            '</span></div>';
        }).join('') + '</div>';
      $$('.tbp-row', panel).forEach(function (r) {
        var w = W.filter(function (x) { return x.id === r.dataset.id; })[0];
        // pointing at a row outlines the window it's about
        var win = $('.tbw-' + w.id, wins);
        function peek(on) { win.classList.toggle('peek', on); }
        r.addEventListener('pointerenter', function () { peek(true); });
        r.addEventListener('pointerleave', function () { peek(false); });
        r.addEventListener('focusin', function () { peek(true); });
        r.addEventListener('focusout', function () { peek(false); });
        $$('button', r).forEach(function (b) {
          b.addEventListener('click', function () {
            mode[w.id] = b.dataset.m;
            $$('button', r).forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
            paintWin(w);
            reach(2);
            if (mode[w.id] !== shown[w.id]) say('Saved for <b>' + esc(w.name) + '</b>. Hyprland sets the bar when a window opens, so this one stays as it is until it opens again. ' +
              (w.id === 'helium' ? 'Close the panel (<kbd>Esc</kbd>), then click <b>Open Helium again</b>.' : 'Click <b>Open ' + esc(w.name) + ' again</b> on its window.'));
            else say(esc(w.say[mode[w.id]]));
          });
        });
      });
      $$('.tbp-all button', panel).forEach(function (b) {
        b.addEventListener('click', function () { say('<b>All title bars</b> turns every bar on or off at once. Apps you set one by one stay as you set them. Try a single app instead.'); });
      });
    }
    function show(how) {
      if (open) return;
      open = true;
      drawPanel();
      desk.classList.add('panel');
      panel.setAttribute('aria-hidden', 'false');
      $$('button', panel).forEach(function (b) { b.tabIndex = 0; });
      reach(1);
      say((how === 'launcher' ? 'Opened from the launcher. ' : 'Opened with ' + comboHTML('Super+Shift+T') + '. ') + 'Pick <b>Auto</b>, <b>On</b> or <b>Off</b> next to an app.');
      later(function () { var f = $('.tbp-row button[aria-pressed="false"]', panel); if (f && desk.contains(document.activeElement)) f.focus({ preventScroll: true }); }, 300);
    }
    function hide() {
      if (!open) return;
      open = false;
      desk.classList.remove('panel');
      panel.setAttribute('aria-hidden', 'true');
      $$('button', panel).forEach(function (b) { b.tabIndex = -1; });
      var p = W.filter(function (w) { return mode[w.id] !== shown[w.id]; });
      if (p.length) {
        say('Now open <b>' + esc(p[0].name) + '</b> again: click <b>Open ' + esc(p[0].name) + ' again</b> on its window.');
        later(function () { var r = $('.tbw-' + p[0].id + ' .tbre', wins); if (r && desk.contains(document.activeElement)) r.focus({ preventScroll: true }); }, 250);
      }
    }
    function viaKeys() {
      if (open) { hide(); return; }
      wisp('Super+Shift+T');
      later(function () { show('keys'); }, 280);
    }
    // The launcher: type "title bars", the entry comes up, Enter
    function viaLauncher() {
      if (open) hide();
      clearInterval(typing);
      var q = $('#tblq'), word = 'title bars', i = 0;
      q.textContent = '';
      launch.classList.add('in'); launch.classList.remove('hit');
      if (calm()) { q.textContent = word; launch.classList.add('hit'); pend.push(setTimeout(function () { launch.classList.remove('in'); show('launcher'); }, 400)); return; }
      typing = setInterval(function () {
        q.textContent = word.slice(0, ++i);
        if (i >= 4) launch.classList.add('hit');
        if (i >= word.length) {
          clearInterval(typing);
          pend.push(setTimeout(function () { launch.classList.remove('in'); show('launcher'); }, 520));
        }
      }, 70);
    }
    // The keys you pressed, shown for a moment like the real Wisp
    function wisp(c) {
      var wp = $('.tbwisp', desk);
      if (!wp) { wp = el('div', 'tbwisp'); desk.appendChild(wp); }
      wp.innerHTML = comboHTML(c);
      wp.classList.remove('in'); void wp.offsetWidth; wp.classList.add('in');
    }

    var ctl = $('#tbctl');
    [['Super+Shift+T', 'Open Title bars', viaKeys, 'tbk'], [null, 'From the launcher', viaLauncher, 'tbl'], [null, 'Start over', reset]].forEach(function (c) {
      var b = el('button', 'ctl' + (c[3] ? ' ' + c[3] : ''), (c[0] ? comboHTML(c[0]) : ph(c[3] === 'tbl' ? 'magnifying-glass' : 'arrow-counter-clockwise')) + '<span>' + esc(c[1]) + '</span>');
      b.type = 'button';
      b.addEventListener('click', c[2]);
      ctl.appendChild(b);
    });
    desk.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && open) { hide(); desk.focus({ preventScroll: true }); e.preventDefault(); return; }
      if (e.target !== desk) return;
      if ((e.key === 'T' || e.key === 't') && !e.ctrlKey && !e.altKey) { e.preventDefault(); viaKeys(); }
    });
    desk.addEventListener('click', function (e) { if (open && !panel.contains(e.target) && !e.target.closest('.tbre')) hide(); });

    function reset() {
      hide(); clearInterval(typing); pend.forEach(clearTimeout); pend = []; launch.classList.remove('in');
      W.forEach(function (w) { mode[w.id] = w.def; shown[w.id] = w.def; paintWin(w); });
      step = 0; reach(0);
      say('Press <kbd>Shift</kbd>+<kbd>T</kbd> with the desktop selected, or use the buttons. On your desktop it\'s ' + comboHTML('Super+Shift+T') + '.');
    }
    reset();
  }

  /* -------------------------------------------------------------- colors */
  // The colorful ones (any: true) are small copies, in walls/, of wallpapers the installer
  // adds to Pictures → Wallpapers → Any; their colors were measured from the pictures.
  // The rest are the image's own brand wallpapers, one per mode.
  var WALLS = [
    { id: 'anime-crimson-peaks', any: true, name: 'Crimson peaks', dark: ['#2A1512', '#5A1F20', '#F6A354'], light: ['#F6E4D8', '#E8C3B0', '#B8452A'] },
    { id: 'pixel-vivid-bioluminescent-grotto', any: true, name: 'Glowing grotto', dark: ['#0E1A2C', '#0F4A5A', '#19B4B2'], light: ['#DFF2F1', '#B6DEDC', '#0F7F7D'] },
    { id: 'pixel-vivid-bazaar-loft', any: true, name: 'Bazaar loft', dark: ['#231F3D', '#3A3661', '#A06DD9'], light: ['#EFE6F6', '#D9C6EB', '#6A3FA8'] },
    { id: 'pixel-vivid-coastal-tram', any: true, name: 'Coastal tram', dark: ['#2A1A0E', '#632308', '#1FB8D1'], light: ['#F5EBDA', '#E5CFA8', '#0270EB'] },
    { id: 'pixel-vivid-sakura-teaboat', any: true, name: 'Sakura teaboat', dark: ['#2B2422', '#4E4541', '#E19DA6'], light: ['#F7ECEC', '#EBCFD3', '#A54C5A'] },
    { id: 'painterly-minimal-aurora-peaks', any: true, name: 'Aurora peaks', dark: ['#0F1830', '#1F2A4C', '#65A3A9'], light: ['#E3ECEE', '#C4D6DA', '#2D6E78'] },
    { id: 'procession', name: 'Procession', dark: ['#1A2847', '#2C3D63', '#4F8DF5'], light: ['#D7CCBB', '#BAAC96', '#2B5FD0'] }
  ];
  function wallSrc(w, mode) { return w.any ? 'walls/' + w.id + '.webp' : '../../backgrounds/oni-blue/' + mode + '/oni-blue-' + w.id + '-' + mode + '.png'; }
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
      ['#sw1', '#sw2', '#sw3'].forEach(function (id, k) {
        var s = $(id);
        s.style.background = c[k];
        if (!instant) { s.classList.remove('swpop'); void s.offsetWidth; s.classList.add('swpop'); }
      });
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
    // Sped up: a new wallpaper every 5 seconds here (every 15 minutes on your desktop)
    var STEPS = 50; // ticks of 100 ms
    function drawRing() { ring.style.strokeDashoffset = String(100.5 * (1 - mins / STEPS)); }
    function tick() {
      if (!visible || document.hidden) return;
      mins++;
      if (mins >= STEPS) apply(cur + 1); else drawRing();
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
        var lbl = $('#rotbtn').parentNode;
        var note = el('small', 'hint', 'Sped up here: a new one every 5 seconds.');
        note.style.margin = '0';
        lbl.appendChild(note);
      },
      visible: function (v) { visible = v; clearInterval(timer); timer = v ? setInterval(tick, 100) : null; },
      // The demo starts in the guide's own theme, and switches with it
      follow: function () {
        var t = document.documentElement.getAttribute('data-theme') === 'light' ? 'light' : 'dark';
        var b = $('#cmode [data-mode="' + t + '"]');
        if (b && mode !== t) b.click();
      }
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
      $('#safereset').disabled = busy;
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
        busy = true;   // still mid-story: keep the steps shut until it has gone back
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
    var IC = { store: 'storefront', box: 'package', phone: 'android-logo', term: 'terminal-window' };
    function ic(k) { return ph(IC[k]); }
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
    // One group at a time, so the slide never scrolls
    var box = $('#have'), tabs = $('#havetabs');
    function showGroup(i) {
      var grp = HAVE[i];
      $$('button', tabs).forEach(function (b, k) { b.setAttribute('aria-pressed', String(k === i)); });
      box.innerHTML = '';
      var list = el('div', 'have-list');
      grp.apps.forEach(function (a, k) {
        var c = el('div', 'have-app', '<div class="have-top"><b>' + esc(a.n) + '</b><span class="src' + (a.fh ? ' fh' : '') + '">' +
          esc(a.src || (a.fh ? 'Flathub' : 'Built in')) + '</span></div><p>' + fmt(a.t) + '</p>');
        c.style.animation = 'rowin .5s var(--ease-out) ' + k * 35 + 'ms backwards';
        list.appendChild(c);
      });
      box.appendChild(list);
    }
    HAVE.forEach(function (grp, i) {
      var b = el('button', '', esc(grp.g) + ' <span style="opacity:.6">' + grp.apps.length + '</span>'); b.type = 'button';
      b.addEventListener('click', function () { showGroup(i); });
      tabs.appendChild(b);
    });
    showGroup(1);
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
          var lab = k[2] != null ? k[2] : (LABEL[k[0]] || k[0]);
          b.innerHTML = k[0] === 'Super' ? superIcons() + '<span class="sub">Super</span>' : esc(lab);
          b.setAttribute('aria-label', k[0]);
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
        out.innerHTML = '<div class="rc">' + comboHTML('Super') + '</div><div><div class="ra">Start with Super</div><div class="rs">Click it, or any key. Lit keys do something.</div></div>';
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
      latched.forEach(function (m) { if (mods.indexOf(m) < 0) mods.push(m); }); // keys clicked on screen count too, as on a click
      press(mods, k);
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
    // One strip: the question on the left, the score and Show me on the right, the
    // answer under it. The keyboard below stays full size.
    var QHELP = 'Click the keys: hold-keys first, then the key. A tap of Super is Super twice.';
    function askQ() {
      var q = quiz.qs[quiz.i];
      quizBox.className = 'quiz';
      quizBox.innerHTML =
        '<div class="qbar"><i style="width:' + (quiz.i / quiz.qs.length * 100) + '%"></i></div>' +
        '<div class="qrow">' +
          '<span class="qnum" aria-label="Question ' + (quiz.i + 1) + ' of ' + quiz.qs.length + '">' + (quiz.i + 1) + '<small>/' + quiz.qs.length + '</small></span>' +
          '<div class="qmain"><span class="qlbl">Which keys?</span><p class="qq">' + esc(q[3]) + '</p></div>' +
          '<span class="qscore" title="' + (S.quizBest ? 'Best ' + S.quizBest : 'Score') + '">' + ph('star') + '<b>' + quiz.score + '</b></span>' +
          '<button class="ctl" type="button" id="qskip">' + ph('eye') + 'Show me</button>' +
        '</div>' +
        '<p class="qres" aria-live="polite">' + esc(QHELP) + '</p>';
      $('#qskip').onclick = function () { reveal(false); };
    }
    function bump(cls) {
      quizBox.classList.remove('yay', 'nope'); void quizBox.offsetWidth; quizBox.classList.add(cls);
    }
    function same(c, q) {
      var a = BYCOMBO[c];
      return a && a.act.replace(' (tap and release)', '') === q[2].replace(' (tap and release)', '');
    }
    function answer(c) {
      if (!quiz || quiz.done || quiz.wait) return;
      var q = quiz.qs[quiz.i];
      latched = []; paint();
      if (same(c, q)) { quiz.score++; reveal(true, c); return; }
      var r = $('.qres', quizBox);
      r.className = 'qres no';
      r.innerHTML = comboHTML(c) + ' <span>' + (BYCOMBO[c] ? esc(BYCOMBO[c].act.replace(' (tap and release)', '')) : 'does nothing by default') + '.</span> Not this one: try again, or <b>Show me</b>.';
      bump('nope');
    }
    function reveal(ok, c) {
      var q = quiz.qs[quiz.i];
      quiz.wait = true;
      var r = $('.qres', quizBox);
      r.className = 'qres' + (ok ? ' ok' : ' show');
      r.innerHTML = (ok ? ph('check-circle') + '<span>Right:</span> ' : '<span>It\'s</span> ') + comboHTML(c || q[1]);
      if (ok) { bump('yay'); var sc = $('.qscore b', quizBox); if (sc) sc.textContent = quiz.score; }
      // The answer's keys stay lit for a moment, so you can see where they are
      var ks = splitCombo(c || q[1]);
      $$('.key', kb).forEach(function (b) { if (ks.indexOf(b.dataset.k) >= 0) b.classList.add('ans'); });
      setTimeout(function () { $$('.key.ans', kb).forEach(function (b) { b.classList.remove('ans'); }); }, ok ? 1200 : 2600);
      var sk = $('#qskip'); sk.innerHTML = 'Next' + ph('arrow-right'); sk.onclick = next;
      if (ok) quiz.auto = setTimeout(function () { if (quiz && quiz.wait) next(); }, calm() ? 900 : 1300);
    }
    function next() {
      if (!quiz) return;
      clearTimeout(quiz.auto);
      quiz.wait = false; quiz.i++;
      if (quiz.i < quiz.qs.length) { askQ(); return; }
      quiz.done = true;
      if (quiz.score > S.quizBest) { S.quizBest = quiz.score; save(); }
      var all = quiz.score === quiz.qs.length;
      quizBox.className = 'quiz done' + (all ? ' all' : '');
      quizBox.innerHTML = '<div class="qbar"><i style="width:100%"></i></div>' +
        '<div class="qrow"><span class="qnum big">' + quiz.score + '<small>/' + quiz.qs.length + '</small></span>' +
        '<div class="qmain"><span class="qlbl">' + (all ? 'Perfect' : 'Done') + (S.quizBest ? ' · best ' + S.quizBest : '') + '</span><p class="qq">' +
        (all ? 'Every one. You know your way around.' : quiz.score >= 5 ? 'Nicely done. The rest will come with use.' : 'A fine start. Super+/ shows the list whenever you need it.') +
        '</p></div><button class="ctl" type="button" id="qagain">' + ph('arrow-counter-clockwise') + 'Again</button></div>';
      if (all) { bump('yay'); burst($('.qnum', quizBox), 22); }
      $('#qagain').addEventListener('click', startQuiz);
    }
    $$('#kbmode button').forEach(function (b) {
      b.addEventListener('click', function () {
        mode = b.dataset.mode;
        $$('#kbmode button').forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
        quizBox.hidden = mode !== 'quiz';
        kb.closest('.kb-wrap').classList.toggle('quizzing', mode === 'quiz');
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
      ].map(function (m) { return '<div class="note"><span class="ni"><svg class="ph" aria-hidden="true"><use href="#ph-mouse-simple"/></svg></span><div><b>' + esc(m[0].replace('Super', keyLabel('Super'))) + '</b><p>' + esc(m[1]) + '</p></div></div>'; }).join('');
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
        li.innerHTML = '<input type="checkbox" id="todo-' + t[0] + '"' + (S.todo[t[0]] ? ' checked' : '') + '><label for="todo-' + t[0] + '"><span class="box" aria-hidden="true"><svg class="ph" aria-hidden="true"><use href="#ph-check"/></svg></span><span class="t">' + fmt(t[1]) + '</span></label>';
        $('input', li).addEventListener('change', function (e) {
          S.todo[t[0]] = e.target.checked; save(); progress(true);
          if (e.target.checked) burst($('.box', li), 8);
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
        burst(mark, 26);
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
    // What each part is called where you come from
    var LIKE = {
      windows: { bar: 'Taskbar and system tray', launcher: 'Start menu', dock: 'Pinned taskbar apps', notif: 'Notification Center', cc: 'Quick Settings / Action Center', lock: 'Lock screen', settings: 'Settings', walls: 'Personalize → Background' },
      mac: { bar: 'The menu bar', launcher: 'Spotlight and Launchpad', dock: 'The Dock', notif: 'Notification Center', cc: 'Control Center', lock: 'Lock screen', settings: 'System Settings', walls: 'Wallpaper settings' },
      linux: { bar: 'Waybar', launcher: 'rofi or fuzzel', dock: 'nwg-dock', notif: 'mako or swaync', cc: 'A quick-settings panel', lock: 'hyprlock or swaylock', settings: 'One settings app for all of it', walls: 'swww or hyprpaper, with matugen colors' },
      'new': { bar: 'The status bar on a phone', launcher: 'The list of all apps', dock: 'Favorite apps at the bottom', notif: 'Notifications', cc: 'Pull-down quick settings', lock: 'Lock screen', settings: 'The Settings app', walls: 'Choosing a wallpaper' }
    };
    var likeBox = $('#dmslike');
    function show(id) {
      var p = PARTS.filter(function (x) { return x[0] === id; })[0];
      desk.setAttribute('data-part', id);
      $$('button', box).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.id === id)); b.classList.toggle('on', b.dataset.id === id); });
      $$('div', likeBox).forEach(function (d) { d.classList.toggle('on', d.dataset.id === id); });
      live.innerHTML = fmt(p[3]);
    }
    function draw() {
      var cur = desk.getAttribute('data-part') || 'bar', lk = LIKE[curPath()];
      box.innerHTML = ''; likeBox.innerHTML = '';
      var where = { windows: 'On Windows', mac: 'On a Mac', linux: 'Elsewhere', 'new': 'On a phone' }[curPath()];
      PARTS.forEach(function (p, i) {
        var b = el('button', 'ctl', (p[2] ? comboHTML(p[2]) : '') + '<span>' + esc(p[1]) + '</span>');
        b.type = 'button'; b.dataset.id = p[0];
        b.addEventListener('click', function () { show(p[0]); });
        box.appendChild(b);
        if (i > 5) return; // the list on the left keeps to the six you meet first
        var d = el('div', '', '<span><small>' + where + '</small>' + esc(lk[p[0]]) + '</span><svg class="ph" aria-hidden="true"><use href="#ph-arrow-right"/></svg><span><small>On Oni Blue</small><b>' + esc(p[1]) + '</b></span>');
        d.dataset.id = p[0]; d.tabIndex = 0; d.setAttribute('role', 'button');
        d.addEventListener('click', function () { show(p[0]); });
        d.addEventListener('mouseenter', function () { show(p[0]); });
        d.addEventListener('keydown', function (e) { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); show(p[0]); } });
        likeBox.appendChild(d);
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
        else if (x[2] === 'light') pv = '<span class="ups"><svg class="ph" width="22" height="22" aria-hidden="true"><use href="#ph-sun"/></svg>Next to the weather</span>';
        else if (x[2] === 'bars') pv = '<a class="ctl" href="#titlebars">See title bars →</a>';
        else if (x[2] === 'wisp') pv = '<span class="wisp show" style="transform:scale(.85)"><span class="wdot"></span><span class="wtxt">Opening Files</span></span>';
        else if (x[2] === 'color') pv = '<span class="sws"><button type="button" style="background:#4F8DF5" data-hex="#4F8DF5" aria-label="Pick #4F8DF5"></button><button type="button" style="background:#F3ECE0" data-hex="#F3ECE0" aria-label="Pick #F3ECE0"></button><button type="button" style="background:#2B5FD0" data-hex="#2B5FD0" aria-label="Pick #2B5FD0"></button></span><span class="hex" aria-live="polite">#4F8DF5</span>';
        else if (x[2] === 'emoji') pv = '<span class="emo"><input type="search" aria-label="Search emoji by name" placeholder="Try: fire, moon, heart"><div aria-live="polite"></div></span>';
        else pv = '<span class="ups"><svg class="ph" width="22" height="22" aria-hidden="true"><use href="#ph-battery-charging-vertical"/></svg>Set up with <code>oni-setup-ups</code></span>';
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
        if (!batt.closest('.slide').classList.contains('on')) return;   // each tick rewrites text the stage observer watches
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
      toast.innerHTML = '<svg class="ph" width="18" height="18" style="color:var(--accent)" aria-hidden="true"><use href="#ph-check"/></svg>Charge limit applied';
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
    var pback = null, msgs = $('#bpmsgs'), picker = $('#picker'), cards = $('#pcards'), plink = $('#plink'), live = $('#bplive'), desk = $('#bpdesk');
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
        c.innerHTML = '<span class="num">' + (i + 1) + '</span><span class="pav" aria-hidden="true">' + p.n.charAt(0) + '</span><span>' + esc(p.n) + '</span><small>' + esc(p.b) + '</small>';
        var main = el('button', 'pcard-open', ph(url ? 'arrow-square-out' : 'app-window') + (url ? 'Open link' : 'New window'));
        main.type = 'button'; main.className = 'pgo';
        main.addEventListener('click', function () { openIn(i, pending, false); });
        var pr = el('button', 'priv', ph('detective') + 'Private'); pr.type = 'button';
        pr.addEventListener('click', function () { openIn(i, pending, true); });
        c.appendChild(main); c.appendChild(pr);
        cards.appendChild(c);
      });
      if (!picker.contains(document.activeElement)) pback = document.activeElement;
      picker.classList.add('open');
      $('.pgo', cards).focus({ preventScroll: true });
      live.innerHTML = url ? 'The picker asks which profile. Click a card, or press <kbd>1</kbd> to <kbd>3</kbd>.' : comboHTML('Super+B') + ' opens a profile without a link.';
    }
    // Closed, the picker only slides away: the focus goes back to what opened it
    function shut() {
      picker.classList.remove('open');
      if (picker.contains(document.activeElement) && pback) pback.focus({ preventScroll: true });
    }
    function openIn(i, url, priv, auto) {
      var p = PROF[i];
      shut();
      if (opened) opened.remove();
      opened = el('div', 'opened', '<div class="bar"><i></i>' + (priv ? ph('detective', 'spy') : '') + esc(p.n) + (priv ? ' · private' : '') + '</div><div class="url">' + esc(url || 'New tab') + '</div><div class="lines"><i></i><i style="width:70%"></i><i style="width:85%"></i></div>');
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
      remember = {}; rememberNext = false; syncRem(); shut();
      if (opened) { opened.remove(); opened = null; }
      live.textContent = 'Forgotten. Every link asks again.';
    });
    picker.addEventListener('keydown', function (e) {
      var m = /^Digit([1-3])$/.exec(e.code);
      if (m) { e.preventDefault(); openIn(Number(m[1]) - 1, pending, e.shiftKey); }
      else if (e.key === 'r' || e.key === 'R') { e.preventDefault(); rememberNext = !rememberNext; syncRem(); live.innerHTML = rememberNext ? '<kbd>R</kbd>: this site will remember the profile you pick.' : 'Not remembering.'; }
      else if (e.key === 's' || e.key === 'S') { e.preventDefault(); live.innerHTML = 'On your desktop, <kbd>S</kbd> (or the gear) opens the picker\'s settings: when links ask, a default profile, <b>Never ask</b> and more.'; }
      else if (e.key === 'Escape') { shut(); live.textContent = 'Cancelled. Nothing opened.'; }
    });
  }

  /* --------------------------------------------------------- default apps */
  function initOpens() {
    var I = { img: 'file-image', music: 'music-notes', video: 'film-strip', text: 'file-text', zip: 'file-zip',
              pdf: 'file-pdf', link: 'link', folder: 'folder-open' };
    function ic(k) { return ph(I[k]); }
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

  /* ---------------------------------------------------------------- sky */
  // Three layers of stars on a canvas behind the stage. They drift a little as you move
  // through the slides (the near ones further), and lean toward the pointer.
  var SKY = (function () {
    var cv = $('#stars'), cx = cv.getContext('2d'), stars = [], seed = 7;
    var pos = 0, want = 0, mx = 0, my = 0, tmx = 0, tmy = 0, raf = 0, W = 0, H = 0, dpr = 1;
    function rnd() { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }
    for (var i = 0; i < 260; i++) {
      var z = i < 150 ? 1 : i < 230 ? 2 : 3; // far, middle, near
      stars.push({ x: rnd(), y: rnd(), z: z, r: z === 3 ? 1.3 + rnd() : z === 2 ? .9 + rnd() * .6 : .5 + rnd() * .5, o: .25 + rnd() * .6 });
    }
    function size() {
      dpr = Math.min(2, window.devicePixelRatio || 1);
      W = innerWidth; H = innerHeight;
      cv.width = W * dpr; cv.height = H * dpr;
      draw();
    }
    function draw() {
      var light = document.documentElement.getAttribute('data-theme') === 'light';
      cx.setTransform(dpr, 0, 0, dpr, 0, 0);
      cx.clearRect(0, 0, W, H);
      cx.fillStyle = light ? '#0F1B31' : '#F3ECE0';
      stars.forEach(function (s) {
        var px = ((s.x * W - pos * s.z * 26 + mx * s.z * 6) % W + W) % W;
        var py = ((s.y * H + my * s.z * 5) % H + H) % H;
        cx.globalAlpha = s.o * (light ? .35 : 1);
        cx.beginPath(); cx.arc(px, py, s.r, 0, 6.2832); cx.fill();
      });
    }
    function step() {
      raf = 0;
      pos += (want - pos) * (calm() ? 1 : .07);
      mx += (tmx - mx) * .08; my += (tmy - my) * .08;
      draw();
      if (Math.abs(want - pos) > .002 || Math.abs(tmx - mx) > .01 || Math.abs(tmy - my) > .01) raf = requestAnimationFrame(step);
    }
    function kick() { if (!raf) raf = requestAnimationFrame(step); }
    window.addEventListener('resize', size);
    document.addEventListener('pointermove', function (e) {
      if (calm()) return;
      tmx = (e.clientX / W - .5) * 2; tmy = (e.clientY / H - .5) * 2; kick();
    }, { passive: true });
    size();
    return { go: function (i) { want = i; kick(); }, redraw: draw };
  })();

  /* --------------------------------------------------------------- tilt */
  // Things marked .tilt lean toward the pointer, like a card in your hand.
  function initTilt() {
    $$('.tilt').filter(function (t) { return !t.matches('.qstack, .copies'); }).forEach(function (t) {
      t.addEventListener('pointermove', function (e) {
        if (calm()) return;
        var r = t.getBoundingClientRect();
        var x = (e.clientX - r.left) / r.width - .5, y = (e.clientY - r.top) / r.height - .5;
        t.style.setProperty('--ry', (x * 14).toFixed(2) + 'deg');
        t.style.setProperty('--rx', (-y * 10).toFixed(2) + 'deg');
      });
      t.addEventListener('pointerleave', function () { t.style.setProperty('--ry', '0deg'); t.style.setProperty('--rx', '0deg'); });
    });
  }

  /* ---------------------------------------------------- what do you know */
  // Plain questions: have you heard of it? Never "can you configure it".
  var KNOW = [
    { id: 'hyprland', ch: 'hypr', name: 'Hyprland', what: 'The part that arranges your windows',
      ico: 'squares-four' },
    { id: 'dms', ch: 'dms', name: 'DMS', what: 'The bar, launcher and settings around your windows',
      ico: 'app-window' },
    { id: 'quickshell', ch: null, name: 'Quickshell', what: 'What DMS is built with (you never have to touch it)',
      ico: 'cube' },
    { id: 'silverblue', ch: 'safe', name: 'Fedora Silverblue', what: 'The system underneath, which updates in one piece',
      ico: 'stack' },
    { id: 'flatpak', ch: 'apps', name: 'Flatpak and Flathub', what: 'Where most apps come from',
      ico: 'package' }
  ];
  var KNOWOPT = ['New to me', 'Heard of it', 'I know it'];
  /* ------------------------------------------------------- the Super key */
  // Right after where you come from: the one key most shortcuts start with, drawn as
  // the key on your keyboard. Another Linux gets asked which key it has.
  function initSuper() {
    var pick = $('#superpick'), big = $('#superbig'), row = $('#superrow'), lede = $('#superlede'), live = $('#superlive');
    if (!pick) return function () {};
    var MAC = '<span class="kk">control</span><span class="kk">option</span>';
    function draw() {
      var k = superKind(), ask = S.path === 'linux' && !S.superKey;
      $$('button', pick).forEach(function (b) { b.setAttribute('aria-pressed', String(!ask && b.dataset.k === k)); });
      pick.classList.toggle('ask', ask);
      big.innerHTML = '<span class="sr-only">Super</span>' + superIcons();
      big.setAttribute('aria-label', 'Super, ' + superName() + '. Tap it');
      row.dataset.k = k;
      row.querySelectorAll('.kk').forEach(function (x) { x.remove(); });
      if (k === 'cmd') big.insertAdjacentHTML('beforebegin', MAC);
      else { big.insertAdjacentHTML('beforebegin', '<span class="kk">Ctrl</span>'); big.insertAdjacentHTML('afterend', '<span class="kk">Alt</span>'); }
      lede.innerHTML = ask
        ? 'Most shortcuts start with one key, called <b>Super</b>. Which one is it on your keyboard?'
        : 'Most shortcuts start with one key, called <b>Super</b>. On your keyboard it\'s ' +
          (k === 'cmd' ? '<b>⌘ Command</b>, beside the space bar.' : k === 'both' ? 'the <b>Windows key</b> on a PC, <b>⌘ Command</b> on a Mac.' : 'the one with the <b>Windows logo</b>.');
    }
    $$('button', pick).forEach(function (b) {
      b.addEventListener('click', function () {
        S.superKey = b.dataset.k; save();
        draw(); paintSuper(); REDRAW.forEach(function (f) { if (f !== draw) f(); });
        live.innerHTML = fmt('From here on, every shortcut shows it that way, like {Super+T} for a terminal.');
      });
    });
    big.addEventListener('click', function () {
      big.classList.remove('tap'); void big.offsetWidth; big.classList.add('tap');
      live.innerHTML = fmt('That\'s a tap. On its own it opens the launcher. Hold it and press another key for a shortcut: {Super+T} opens a terminal.');
    });
    draw();
    return draw;
  }

  function initKnow() {
    var box = $('#know');
    function draw() {
      box.innerHTML = '';
      KNOW.forEach(function (k) {
        var v = S.know[k.id];
        var row = el('div', 'kn', '<span class="ki">' + ph(k.ico) + '</span><div><b>' + esc(k.name) + '</b><span>' + esc(k.what) + '</span></div>');
        if (v != null) row.setAttribute('data-v', v);
        var seg = el('div', 'seg'); seg.setAttribute('role', 'group'); seg.setAttribute('aria-label', k.name);
        KNOWOPT.forEach(function (o, i) {
          var b = el('button', '', esc(o)); b.type = 'button';
          b.setAttribute('aria-pressed', String(v === i));
          b.addEventListener('click', function () { answer(k, i); });
          seg.appendChild(b);
        });
        row.appendChild(seg);
        box.appendChild(row);
      });
    }
    function answer(k, i) {
      S.know[k.id] = i;
      // "I know it" ticks that chapter in the bar, unless you already said how you feel
      if (k.ch) {
        if (i === 2 && !S.comfort[k.ch]) { S.comfort[k.ch] = 'yes'; S.fromKnow[k.ch] = 1; }
        else if (i < 2 && S.fromKnow[k.ch]) { delete S.comfort[k.ch]; delete S.fromKnow[k.ch]; }
      }
      save(); draw(); DECK.bar(); drawChecks(); drawMap();
    }
    draw();
    return draw;
  }

  /* ------------------------------------------------------ the chapter checks */
  var CHAPTERS = [
    { id: 'hello', name: 'Welcome' },
    { id: 'oni', name: 'Oni Blue', check: 'Oni Blue', tk: [
      'Oni Blue is the operating system: it runs your computer, like {OS}.',
      'It\'s made of pieces: Hyprland for windows, DMS around them, Fedora Silverblue underneath.',
      'You don\'t need the names to use it. They help when you search for help.'] },
    { id: 'hypr', name: 'Hyprland', check: 'Hyprland', tk: [
      'Hyprland places your windows: they split the screen instead of piling up.',
      'Drag a title bar to move a window. {Super+Shift+F} makes one float.',
      'You have ten desktops: {Super+1} to {Super+0}, or swipe with three fingers.'] },
    { id: 'dms', name: 'DMS', check: 'DMS', tk: [
      'DMS is the bar, launcher, dock, quick settings and settings: everything around your windows.',
      'Tap {Super} or click the logo in the dock for the launcher. {Super+I} for settings.',
      'Colors come from your wallpaper. Plugins like Wisp add the little things.'] },
    { id: 'safe', name: 'Silverblue', check: 'updates and Fedora Silverblue', tk: [
      'The system updates itself overnight and switches over when you restart.',
      'The version before is always kept. Pick it in the boot menu (hold Shift as the PC starts).',
      'Your files sit apart: updates and going back never touch them.'] },
    { id: 'apps', name: 'Apps', check: 'getting apps', tk: [
      'Bazaar is the app store. Apps from it update on their own.',
      'Lots is already here: Files, a PDF viewer, a password manager and more.',
      'Links ask which browser profile they belong in, when you have more than one.'] },
    { id: 'daily', name: 'Everyday', check: 'everyday things', tk: [
      'Everything you used before has a place here, mostly a key away.',
      '{Super+/} lists every shortcut any time.',
      'Stuck? {Super+T} opens a terminal: `ujust check-health` checks everything.'] },
    { id: 'ready', name: 'Ready' }
  ];
  var OSNAME = { windows: 'Windows did', mac: 'macOS did', linux: 'your last distro did', 'new': 'iOS or Android does on a phone' };
  function chName(id) { return CHAPTERS.filter(function (c) { return c.id === id; })[0]; }
  var CHECKICON = '<svg class="ph" aria-hidden="true"><use href="#ph-check"/></svg>';
  function drawChecks() {
    $$('[data-check]').forEach(function (box) {
      var c = chName(box.getAttribute('data-check'));
      var v = S.comfort[c.id];
      box.setAttribute('data-comfort', v || '');
      var said = v === 'yes' ? '<b>Ticked.</b> It shows in the bar at the top.' : v === 'no' ? '<b>Saved for later.</b> It\'s marked in the bar so you can come back any time.' : '';
      box.innerHTML =
        '<div class="cmark" data-a="1">' + ph(CHIC[c.id] || 'check-circle') + '</div>' +
        '<p class="eyebrow" data-a="1">' + ph(CHIC[c.id] || 'check-circle', 'eb') + esc(c.name) + ' · Quick check</p>' +
        '<h2 tabindex="-1" data-a="1">Comfortable with <em>' + esc(c.check) + '</em> yet?</h2>' +
        '<div class="takeaways" data-a="2">' + c.tk.map(function (t) { return '<div class="tk"><i>' + CHECKICON + '</i><span>' + fmt(t.replace('{OS}', OSNAME[curPath()])) + '</span></div>'; }).join('') + '</div>' +
        '<div class="ask" data-a="3"><button class="bigbtn yes" type="button" data-comfort="yes">' + CHECKICON.replace('aria-hidden', 'style="animation:none" aria-hidden') + 'Yes, I\'ve got it</button>' +
        '<button class="bigbtn no" type="button" data-comfort="no">Not yet, I\'ll come back</button></div>' +
        '<p class="said" data-a="4" aria-live="polite">' + said + '</p>' +
        (v === 'no' ? '<button class="ctl" type="button" data-go="' + DECK.first(c.id) + '">Go over it again now</button>' : '');
      $$('[data-comfort]', box).forEach(function (b) {
        b.addEventListener('click', function () {
          S.comfort[c.id] = b.getAttribute('data-comfort'); delete S.fromKnow[c.id]; save();
          drawChecks(); DECK.bar(); drawMap();
          $('[data-comfort="' + S.comfort[c.id] + '"]', box).focus({ preventScroll: true });
          var m = $('.cmark svg', box);
          if (m) m.style.transform = 'rotate(360deg)';
          if (S.comfort[c.id] === 'yes') { burst($('.bigbtn.yes', box), 18); later(function () { if (DECK.cur().contains(box)) DECK.next(); }, 1000); }
        });
      });
    });
  }
  function drawMap() {
    var box = $('#map');
    box.innerHTML = '';
    CHAPTERS.forEach(function (c) {
      if (!c.check) return;
      var v = S.comfort[c.id];
      var b = el('button', 'mt', '<b>' + esc(c.name) + '</b><span class="ms"><i></i>' + (v === 'yes' ? 'Comfortable' : v === 'no' ? 'Come back to this' : 'Not answered yet') + '</span>');
      b.type = 'button'; b.setAttribute('data-comfort', v || '');
      b.setAttribute('data-go', DECK.first(c.id));
      box.appendChild(b);
    });
  }

  /* ---------------------------------------------------------------- deck */
  /* --------------------------------------------------------------- icons */
  // Buttons, chips and cards get a Phosphor icon by what they say. New ones are
  // decorated as the demos draw them.
  var CHIC = { hello: 'hand-waving', oni: 'planet', hypr: 'squares-four', dms: 'app-window', safe: 'shield-check',
               apps: 'shopping-bag-open', daily: 'sun-horizon', ready: 'rocket-launch' };
  var LABEL_ICON = {
    'launcher': 'magnifying-glass', 'terminal': 'terminal-window', 'files': 'folder-open', 'close': 'x',
    'flip split': 'arrows-clockwise', 'float': 'picture-in-picture', 'snap left': 'arrow-line-left',
    'snap right': 'arrow-line-right', 'maximize': 'corners-out', 'restore': 'corners-in', 'fullscreen': 'arrows-out',
    'open a dialog': 'chat-centered', 'start over': 'arrow-counter-clockwise', 'previous': 'caret-double-left',
    'next': 'caret-double-right', 'new desktop': 'plus-square', 'overview': 'squares-four',
    'carry the window': 'hand-grabbing', 'bar': 'rows', 'dock': 'dots-nine', 'notifications': 'bell',
    'control center': 'sliders-horizontal', 'quick settings': 'sliders-horizontal', 'lock screen': 'lock',
    'lock': 'lock', 'settings': 'gear-six', 'wallpaper picker': 'image', 'wallpaper': 'image',
    'browser picker': 'browsers', 'clipboard': 'clipboard-text', 'emoji': 'smiley', 'all shortcuts': 'keyboard',
    'screenshot': 'crop', 'a slow app': 'hourglass-medium', 'open a profile, no link': 'app-window',
    'remember this site': 'push-pin', 'forget everything': 'eraser', 'try a laptop without support': 'prohibit',
    'next one now': 'skip-forward', 'solid': 'square', 'see-through': 'drop-half', 'dark': 'moon', 'light': 'sun',
    'explore': 'compass', 'quiz me': 'question', 'new to me': 'plant', 'heard of it': 'ear',
    'i know it': 'graduation-cap', 'take it apart': 'stack', 'put it back together': 'stack-simple',
    'copy': 'copy', 'clear the ticks': 'eraser', 'start using oni blue': 'rocket-launch',
    'start the tour over': 'arrow-counter-clockwise', 'not yet, i\'ll come back': 'bookmark-simple',
    'go over it again now': 'arrow-counter-clockwise',
    // Help
    'i\'m not sure what\'s wrong': 'question', 'an app misbehaves': 'bug',
    'something broke after an update': 'warning-circle', 'i\'m still stuck': 'lifebuoy',
    // Plugins
    'window transparency': 'drop-half', 'light or dark': 'circle-half', 'title bars': 'app-window',
    'wisp': 'sparkle', 'color picker': 'eyedropper', 'ups monitor': 'battery-charging-vertical',
    // Apps that come with it
    'text editor': 'note-pencil', 'calculator': 'calculator', 'image viewer': 'image', 'camera': 'camera',
    'celluloid': 'film-slate', 'file roller': 'archive', 'akizip': 'file-zip', 'pdf viewer': 'file-pdf',
    'artcraft launcher': 'palette', 'keepassxc': 'password', 'ghostty': 'terminal-window', 'bazaar': 'storefront',
    'gear lever': 'package', 'warehouse': 'warehouse', 'flatseal': 'shield-check', 'disks': 'hard-drives',
    'disk usage analyzer': 'chart-pie-slice', 'system monitor': 'activity', 'resources': 'activity',
    // Chapters (the map, the pieces)
    'oni blue': 'planet', 'hyprland': 'squares-four', 'dms': 'app-window', 'silverblue': 'shield-check',
    'fedora silverblue': 'shield-check', 'apps': 'shopping-bag-open', 'everyday': 'sun-horizon'
  };
  var DECO_SEL = '.ctl, .seg button, .ess, .plug h4, .help-q button, .have-top b, .mt b, .bigbtn, .check button, .cmd button';
  function decorate(root) {
    $$(DECO_SEL, root || document).forEach(function (b) {
      if (b.dataset.ico || $('svg.ph', b)) return;
      var last = b.lastElementChild;
      var label = (b.matches('.ctl, .ess') && last && last.tagName === 'SPAN' && !last.classList.contains('combo') ? last : b).textContent;
      var name = LABEL_ICON[label.replace(/\s+/g, ' ').trim().toLowerCase()];
      b.dataset.ico = name || '-';
      if (name) b.insertAdjacentHTML('afterbegin', ph(name, 'deco'));
    });
  }
  function eyebrowIcons() {
    $$('.slide').forEach(function (s) {
      var eb = $('.eyebrow', s), ic = CHIC[s.dataset.ch];
      if (eb && ic && !$('svg.ph', eb)) eb.insertAdjacentHTML('afterbegin', ph(ic, 'eb'));
    });
  }
  function initIcons() {
    decorate(document); superize($('#stage16'));
    var pend = false;
    new MutationObserver(function () {
      if (pend) return;
      pend = true;
      requestAnimationFrame(function () { pend = false; decorate(document); superize($('#stage16')); });
    }).observe($('#stage16'), { childList: true, subtree: true, characterData: true });
  }

  /* -------------------------------------------------------------- search */
  // One search box for the whole guide, on every slide: the Search button in the top
  // bar, or / (Ctrl+K works too). Type, pick a result, and the guide goes to that slide
  // and lights up the thing you picked.
  var FIND = (function () {
    var box, input, list, foot, items = [], shown = [], sel = 0, back = null, idx = null, docked = false, curIt = null, closing = null;
    // Words people use that the slides don't, pointing at what they mean
    var ALIAS = {
      launcher: 'start menu app menu spotlight search apps open app',
      'all shortcuts': 'keyboard shortcuts hotkeys keybinds cheat sheet',
      updates: 'update upgrade rollback restore broken previous version boot menu',
      bazaar: 'app store install software flathub get apps download',
      wallpaper: 'background picture desktop image theme colors',
      'quick settings': 'wifi bluetooth volume sound brightness control center action center',
      'control center': 'wifi bluetooth volume sound brightness quick settings action center',
      'system tray': 'wifi bluetooth volume clock battery',
      notifications: 'alerts messages notification center',
      'charge limit': 'battery health laptop power',
      terminal: 'command line shell console cmd powershell',
      'browser picker': 'browser profile chrome firefox helium links incognito private',
      desktops: 'workspaces virtual desktops spaces',
      'title bars': 'window buttons close minimize maximize',
      'health check': 'help problem broken fix troubleshoot slow',
      screenshot: 'print screen snipping capture',
      'light or dark': 'dark mode light mode night theme'
    };
    var ITEM = 'h3, h4, b, button, label, li, .row, .dms-like > div, .qp';
    // Text with a space between its parts: <kbd>Super</kbd><kbd>B</kbd>Browser → "Super + B Browser"
    function words(e) {
      var out = '';
      (function walk(n) {
        n.childNodes.forEach(function (k) {
          if (k.nodeType === 3) out += k.nodeValue;
          else if (k.nodeType === 1 && k.matches('kbd.sk')) out += ' Super ';
          else if (k.nodeType === 1 && !k.matches('svg, .sr-only, [hidden]')) { out += ' '; walk(k); out += ' '; }
        });
      })(e);
      return out;
    }
    function clean(t) { return (t || '').replace(/\s+/g, ' ').replace(/\s+([,.:;])/g, '$1').trim(); }
    function norm(t) { return clean(t).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/(\w)-(\w)/g, '$1$2'); }
    function build() {
      items = [];
      $$('.slide').forEach(function (s) {
        var ch = s.dataset.ch, chapter = (chName(ch) || {}).name || '';
        var h = $('h2', s), title = clean(h ? h.textContent : s.dataset.title), lede = $('.lede', s);
        var where = chapter + (s.dataset.title && s.dataset.title !== chapter ? ' · ' + s.dataset.title : '');
        var me = { s: s, el: null, t: title, sub: where, hay: norm(title + ' ' + s.dataset.title + ' ' + (lede ? lede.textContent : '')), slide: true, ico: CHIC[ch] || 'presentation' };
        Object.keys(ALIAS).forEach(function (k) { if (me.hay.indexOf(k) >= 0) me.hay += ' ' + ALIAS[k]; });
        items.push(me);
        if (s.classList.contains('checkslide')) return;
        var taken = [], seen = {};
        $$(ITEM, s).forEach(function (e) {
          if (e.closest('.kb, .tryit, .sr-only, .launcher, .picker, .quit, [hidden]')) return;
          var ah = e.closest('[aria-hidden="true"]');
          if (ah && ah !== s) return;               // decoration (the slide itself is hidden until it's on)
          if (taken.some(function (t) { return t.contains(e); })) return;
          var t = clean(words(e));
          if (t.length < 3 || t.length > 110 || t === title || seen[t.toLowerCase()]) return;
          seen[t.toLowerCase()] = 1; taken.push(e);
          var key = norm(t), extra = '';
          Object.keys(ALIAS).forEach(function (k) { if (key.indexOf(k) >= 0) extra += ' ' + ALIAS[k]; });
          var short = clean(words($('b', e) || e));
          var ic = LABEL_ICON[norm(short)] || LABEL_ICON[norm(t)] || (e.matches('li, .row') ? 'keyboard' : 'arrow-elbow-down-right');
          items.push({ s: s, el: e, t: t, sub: where, hay: key + ' ' + norm(title) + extra, ico: ic });
        });
      });
    }
    function score(it, toks) {
      var t = norm(it.t), sc = 0;
      for (var i = 0; i < toks.length; i++) {
        var q = toks[i];
        var inT = t.indexOf(q), inH = it.hay.indexOf(q);
        if (inT < 0 && inH < 0) return -1;
        if (inT === 0) sc += 30;
        else if (inT > 0 && /[\s(·/+-]/.test(t.charAt(inT - 1))) sc += 18;
        else if (inT > 0) sc += 8;
        else sc += 3;
      }
      if (it.slide) sc += 6;
      return sc - Math.min(t.length, 80) / 20;
    }
    function hi(text, toks) {
      toks = toks.filter(function (q) { return q.length > 1; }).map(function (q) { return q.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); });
      if (!toks.length) return esc(text);
      return text.split(new RegExp('(' + toks.join('|') + ')', 'i')).map(function (part, i) { return i % 2 ? '<mark>' + esc(part) + '</mark>' : esc(part); }).join('');
    }
    function render() {
      var q = norm(input.value), toks = q.split(/\s+/).filter(Boolean);
      if (!toks.length) {
        // Nothing typed: the start of every chapter
        var firsts = {};
        shown = items.filter(function (it) { if (!it.slide || firsts[it.s.dataset.ch]) return false; firsts[it.s.dataset.ch] = 1; return true; });
        foot.firstChild.textContent = 'Jump to a part, or type what you\'re looking for.';
      } else {
        shown = items.map(function (it) { return { it: it, sc: score(it, toks) }; })
          .filter(function (x) { return x.sc >= 0; })
          .sort(function (a, b) { return b.sc - a.sc; })
          .slice(0, 8).map(function (x) { return x.it; });
        foot.firstChild.textContent = shown.length ? shown.length + (shown.length === 1 ? ' result' : ' results') : 'Nothing found. Try other words: "wifi", "install", "screenshot".';
      }
      sel = 0;
      list.innerHTML = '';
      shown.forEach(function (it, i) {
        var li = el('li', 'fr' + (it.slide ? ' is-slide' : '') + (it === curIt ? ' cur' : ''),
          '<span class="fi">' + ph(it.ico) + '</span><span class="ft"><b>' + hi(it.t, toks) + '</b><small>' + esc(it.sub) + '</small></span>' + ph('arrow-right', 'fgo'));
        li.id = 'fr-' + i; li.setAttribute('role', 'option');
        li.addEventListener('mousemove', function () { if (sel !== i) { sel = i; mark(); } });
        li.addEventListener('click', function () { choose(i); });
        list.appendChild(li);
      });
      mark();
    }
    function mark() {
      $$('.fr', list).forEach(function (li, i) { li.setAttribute('aria-selected', String(i === sel)); });
      input.setAttribute('aria-activedescendant', shown.length ? 'fr-' + sel : '');
      var on = $('#fr-' + sel);
      if (on) { var t = on.offsetTop, b = t + on.offsetHeight; if (t < list.scrollTop) list.scrollTop = t - 6; else if (b > list.scrollTop + list.clientHeight) list.scrollTop = b - list.clientHeight + 6; }
    }
    function open() {
      if (box.classList.contains('in')) { input.focus(); input.select(); return; }
      clearTimeout(closing);
      back = document.activeElement;
      build();
      box.hidden = false;
      requestAnimationFrame(function () { box.classList.add('in'); });
      input.value = ''; render();
      input.focus();
    }
    function close() {
      if (!box.classList.contains('in')) return;
      var wasDocked = docked;
      box.classList.remove('in');
      closing = setTimeout(function () { box.hidden = true; undock(); }, 260);
      if (wasDocked) {
        // Show where search went: the button flashes for a moment
        var sb = $('#searchbtn');
        sb.classList.remove('flash'); void sb.offsetWidth; sb.classList.add('flash');
        setTimeout(function () { sb.classList.remove('flash'); }, 1300);
        sb.focus({ preventScroll: true });
      } else if (back && back.focus) back.focus({ preventScroll: true });
    }
    // After a pick the search moves to one side and stays open, so you can look at
    // the slide and try other results. The arrows move it to the other side.
    function dock(side) {
      side = side || S.findSide || 'right';
      S.findSide = side; save();
      docked = true;
      box.classList.add('docked');
      box.classList.toggle('left', side === 'left');
      box.setAttribute('aria-modal', 'false');
      $$('.fside', box).forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.side === side)); });
    }
    function undock() {
      docked = false; curIt = null;
      box.classList.remove('docked', 'left');
      box.setAttribute('aria-modal', 'true');
    }
    function choose(i) {
      var it = shown[i];
      if (!it) return;
      curIt = it;
      $$('.fr', list).forEach(function (li, j) { li.classList.toggle('cur', j === i); });
      if (!docked) dock();
      var n = DECK.byName(it.s.dataset.name), moved = n !== DECK.idx();
      if (moved) DECK.go(n);
      if (!it.el) return;
      var e = it.el;
      setTimeout(function () {
        // Inside a list that scrolls: bring it into view there, not the page
        var pane = e.closest('.scrollpane');
        if (pane) pane.scrollTop = Math.max(0, e.offsetTop - pane.offsetTop - pane.clientHeight / 3);
        $$('.found').forEach(function (x) { x.classList.remove('found'); });
        e.classList.add('found');
        setTimeout(function () { e.classList.remove('found'); }, 4200);
      }, moved ? 950 : 60);
    }
    function init() {
      box = el('div', 'finder');
      box.id = 'finder'; box.hidden = true;
      box.setAttribute('role', 'dialog'); box.setAttribute('aria-modal', 'true'); box.setAttribute('aria-label', 'Search the guide');
      box.innerHTML =
        '<div class="fpanel">' +
          '<div class="fin">' + ph('magnifying-glass') +
            '<input id="findq" type="text" role="combobox" aria-expanded="true" aria-controls="findres" aria-autocomplete="list" autocomplete="off" spellcheck="false" placeholder="Search the guide: shortcuts, apps, updates, wallpapers…">' +
            '<kbd class="fesc">Esc</kbd>' +
            '<span class="fsides" role="group" aria-label="Which side">' +
              '<button class="fside" type="button" data-side="left" aria-label="Move search to the left" title="Move to the left">' + ph('caret-left') + '</button>' +
              '<button class="fside" type="button" data-side="right" aria-label="Move search to the right" title="Move to the right">' + ph('caret-right') + '</button>' +
            '</span>' +
            '<button class="fx" type="button" aria-label="Close search" title="Close (Esc)">' + ph('x') + '</button></div>' +
          '<ul id="findres" role="listbox" aria-label="Results"></ul>' +
          '<div class="ffoot"><span></span><span class="fkeys"><kbd>↑</kbd><kbd>↓</kbd> move <kbd>Enter</kbd> open</span></div>' +
          '<p class="fdocked">' + ph('push-pin') + '<span>Stays open while you look. Pick another, or close with ' + ph('x') + '</span></p>' +
        '</div>';
      $('#stage16').appendChild(box);
      input = $('#findq'); list = $('#findres'); foot = $('.ffoot', box);
      input.addEventListener('input', render);
      input.addEventListener('keydown', function (e) {
        if (e.key === 'ArrowDown') { e.preventDefault(); sel = Math.min(sel + 1, shown.length - 1); mark(); }
        else if (e.key === 'ArrowUp') { e.preventDefault(); sel = Math.max(sel - 1, 0); mark(); }
        else if (e.key === 'Enter') { e.preventDefault(); choose(sel); }
        else if (e.key === 'Escape') { e.preventDefault(); close(); }
        else if (e.key === 'Tab' && !docked) { e.preventDefault(); }
      });
      box.addEventListener('mousedown', function (e) { if (e.target === box && !docked) close(); });
      $('.fx', box).addEventListener('click', function () { close(); });
      $$('.fside', box).forEach(function (b) { b.addEventListener('click', function () { dock(b.dataset.side); }); });
      box.addEventListener('keydown', function (e) { if (e.key === 'Escape' && e.target !== input) { e.preventDefault(); close(); } });
      // The button in the top bar, and one on the welcome slide
      var sb = el('button', 'bb', ph('magnifying-glass') + '<span>Search</span>');
      sb.title = 'Search the guide (/)';
      sb.type = 'button'; sb.id = 'searchbtn'; sb.setAttribute('aria-label', 'Search the guide'); sb.setAttribute('data-tip', 'Search the guide (/)');
      sb.addEventListener('click', open);
      $('.barbtns').insertBefore(sb, $('.barbtns').firstChild);
      var hb = $('#startbtn');
      if (hb) {
        var hs = el('button', 'bigbtn ghostbtn', ph('magnifying-glass') + 'Looking for something?');
        hs.type = 'button'; hs.dataset.ico = '-';
        hs.addEventListener('click', open);
        hb.parentNode.insertBefore(hs, hb.nextSibling);
      }
      document.addEventListener('keydown', function (e) {
        var t = e.target, typing = t.closest && t.closest('input, textarea, [contenteditable], .kb, [role="application"], .vask');
        if ((e.key === '/' && !typing && !e.ctrlKey && !e.metaKey) || ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k')) {
          e.preventDefault(); open();
        }
      });
    }
    return { init: init };
  })();

  /* ------------------------------------------------- what to try first */
  // On a slide with something to play with, the thing to try first glows and a small
  // label says what to do. It goes away the moment you touch anything on that slide,
  // and stays away (S.tried) until you reset the guide.
  var HINTS = {
    hello: ['#startbtn', 'Start here', 'below'],
    from: ['#paths .path', 'Pick one'],
    super: ['#superbig', 'Tap it', 'below'],
    know: ['#know > .kn:first-child .seg', 'Answer each one', 'end'],
    pieces: ['#layers > :nth-child(2)', 'Point at a piece', 'end'],
    tiling: ['#tdock', 'Open an app'],
    titlebars: ['#tbctl .tbk', 'Open it'],
    desktops: ['#wstrip > :nth-child(2)', 'Go to desktop 2'],
    dms: ['#dmslike > :nth-child(2)', 'Pick a part', 'end'],
    quickshell: ['#qplanes .q1', 'Point at a layer'],
    colors: ['#walls > :nth-child(2)', 'Pick a wallpaper'],
    plugins: ['#wispctl > :first-child', 'Press it'],
    safe: ['#steps [data-step="1"]', 'Start here'],
    apps: ['#want > :nth-child(3)', 'Pick one'],
    have: ['#havetabs > :last-child', 'See more'],
    opens: ['#files > :nth-child(2)', 'Click a file'],
    browser: ['#bpmsgs .msg:first-child button', 'Click a link'],
    where: ['#fromq', 'Search'],
    keys: ['#kb .key[data-k="Super"]', 'Click Super'],
    mouse: ['#allq', ''],
    battery: ['#plugbtn', 'Plug it in'],
    help: ['#helpq > :nth-child(2)', 'Pick what happened', 'end'],
    firsts: ['#s-firsts li:first-child label', 'Tick it when done']
  };
  var HINT = (function () {
    var timer = null, pill = null;
    S.tried = S.tried || {};
    function clear() {
      clearTimeout(timer);
      $$('.tryglow').forEach(function (e) { e.classList.remove('tryglow'); });
      if (pill) {
        var p = pill;
        pill = null;
        p.classList.remove('in');
        setTimeout(function () { if (p.parentNode) p.parentNode.removeChild(p); }, 400);
      }
    }
    function show(name, slide) {
      clear();
      var h = HINTS[name];
      if (!h || S.tried[name]) return;
      timer = setTimeout(function () {
        if (!slide.classList.contains('on')) return;
        var els = $$(h[0], slide).filter(function (e) { return e.getClientRects().length > 0; });
        if (!els.length) return;
        els.forEach(function (e) { e.classList.add('tryglow'); });
        // The label sits above the first one, in stage pixels (the stage is scaled)
        var k = $('#stage16').getBoundingClientRect().width / 1600;
        var r = els[0].getBoundingClientRect(), sr = slide.getBoundingClientRect();
        if (!h[1]) return;            // a glow only: no label
        pill = el('span', 'tryit', h[1]);
        pill.setAttribute('aria-hidden', 'true');
        var below = h[2] === 'below' || r.top - sr.top < 110 * k;
        pill.classList.toggle('below', below);
        var end = h[2] === 'end';
        pill.classList.toggle('end', end);
        pill.style.left = ((end ? r.right - sr.left - 26 * k : r.left - sr.left + r.width / 2) / k) + 'px';
        pill.style.top = ((below ? r.bottom - sr.top : r.top - sr.top) / k) + 'px';
        slide.appendChild(pill);
        requestAnimationFrame(function () { requestAnimationFrame(function () { if (pill) pill.classList.add('in'); }); });
      }, 1150);
    }
    function tried(name) {
      if (!HINTS[name] || S.tried[name]) return;
      S.tried[name] = 1; save(); clear();
    }
    document.addEventListener('pointerdown', function (e) {
      var s = e.target.closest && e.target.closest('.slide.on');
      if (s && e.target.closest('button, input, label, a, [role="button"], [role="application"], .key, .desk, .qp')) tried(s.dataset.name);
    }, true);
    document.addEventListener('keydown', function (e) {
      var s = e.target.closest && e.target.closest('.slide.on');
      if (s && e.target.closest('input, [role="application"], .kb')) tried(s.dataset.name);
    }, true);
    return { show: show };
  })();

  /* ------------------------------------------------------------ tooltips */
  // One quiet label for buttons that are only an icon, and anything with a title.
  // It waits a moment, like the desktop's own; once one shows, the next comes at once.
  var TIP = (function () {
    var tip, cur = null, timer = null, warm = 0, flashT = null;
    function text(e) { return e.getAttribute('data-tip') || ''; }
    function place(e) {
      var stage = $('#stage16'), k = stage.getBoundingClientRect().width / 1600;
      var r = e.getBoundingClientRect(), sr = stage.getBoundingClientRect();
      var x = (r.left - sr.left + r.width / 2) / k, top = (r.bottom - sr.top) / k + 10;
      var up = top > 820;
      if (up) top = (r.top - sr.top) / k - 10;
      tip.classList.toggle('up', up);
      var w = tip.offsetWidth;
      x = Math.max(w / 2 + 10, Math.min(1600 - w / 2 - 10, x));
      tip.style.left = x + 'px'; tip.style.top = top + 'px';
    }
    function show(e, t) {
      clearTimeout(timer);
      t = t || text(e);
      if (!t) return;
      cur = e;
      tip.textContent = t;
      place(e);
      tip.classList.add('in');
    }
    function hide() {
      clearTimeout(timer);
      if (tip.classList.contains('in')) warm = Date.now();
      tip.classList.remove('in', 'flash');
      cur = null;
    }
    // A title would also show the browser's own: keep it as data-tip instead
    function adopt(e) {
      if (e.hasAttribute('title')) { e.setAttribute('data-tip', e.getAttribute('title')); e.removeAttribute('title'); }
      return e.closest('[data-tip]');
    }
    function find(t) {
      if (!t || !t.closest) return null;
      var e = t.closest('[title], [data-tip], .bb.icon, .navb, .fside, .fx, .bb');
      if (!e) return null;
      if (!e.hasAttribute('data-tip') && !e.hasAttribute('title') && e.getAttribute('aria-label')) e.setAttribute('data-tip', e.getAttribute('aria-label'));
      return adopt(e);
    }
    function flash(e, t, ms) {
      if (!e || !e.getClientRects().length) return;
      show(e, t);
      tip.classList.add('flash');
      clearTimeout(flashT);
      flashT = setTimeout(function () { if (cur === e) hide(); }, ms || 3000);
    }
    function init() {
      tip = el('div', 'tooltip');
      tip.setAttribute('role', 'tooltip');
      $('#stage16').appendChild(tip);
      document.addEventListener('pointerover', function (ev) {
        var e = find(ev.target);
        if (e === cur) return;
        if (!e) { if (cur && !tip.classList.contains('flash')) hide(); return; }
        clearTimeout(timer);
        var wait = Date.now() - warm < 700 || tip.classList.contains('in') ? 0 : 420;
        timer = setTimeout(function () { show(e); }, wait);
      });
      document.addEventListener('pointerdown', function () { if (!tip.classList.contains('flash')) hide(); }, true);
      document.addEventListener('keydown', function (ev) { if (ev.key === 'Escape') hide(); }, true);
      document.addEventListener('focusin', function (ev) {
        var e = find(ev.target);
        if (e && e.matches(':focus-visible')) show(e); else if (!tip.classList.contains('flash')) hide();
      });
      document.addEventListener('focusout', function () { if (!tip.classList.contains('flash')) hide(); });
    }
    return { init: init, flash: flash, set: function (e, t) { e.setAttribute('data-tip', t); e.removeAttribute('title'); if (cur === e) show(e, t); } };
  })();

  /* --------------------------------------------------------------- burst */
  // A little shower of comets from a button: for the good moments.
  function burst(from, n) {
    if (calm() || !from) return;
    var stage = $('#stage16'), k = stage.getBoundingClientRect().width / 1600;
    var r = from.getBoundingClientRect(), sr = stage.getBoundingClientRect();
    var cx = (r.left - sr.left + r.width / 2) / k, cy = (r.top - sr.top + r.height / 2) / k;
    n = n || 14;
    for (var i = 0; i < n; i++) {
      var d = el('i', 'spark' + (i % 3 === 0 ? ' big' : ''));
      var a = (i / n) * Math.PI * 2 + Math.random() * .5, dist = 70 + Math.random() * 70;
      d.style.left = cx + 'px'; d.style.top = cy + 'px';
      d.style.setProperty('--dx', Math.cos(a) * dist + 'px');
      d.style.setProperty('--dy', Math.sin(a) * dist - 20 + 'px');
      d.style.setProperty('--rot', (a * 180 / Math.PI + 90) + 'deg');
      d.style.animationDelay = (Math.random() * 60) + 'ms';
      stage.appendChild(d);
      setTimeout(function (x) { return function () { if (x.parentNode) x.parentNode.removeChild(x); }; }(d), 1100);
    }
  }

  /* ------------------------------------------------- full screen or not */
  // "Let's begin" asks how you'd like to see the tour, then starts. Full screen hides
  // everything else; in a window keeps your desktop in view. The button in the top
  // bar switches any time, and so does F11.
  var VIEW = (function () {
    var box, host = null, then = null, back = null;
    function isFull() { return host ? S.view === 'full' : !!document.fullscreenElement; }
    function set(full) {
      S.view = full ? 'full' : 'window'; save();
      setTimeout(paint, 300);
      if (host) host.postMessage(full ? 'fullscreen-on' : 'fullscreen-off');
      else if (full && !document.fullscreenElement && document.documentElement.requestFullscreen) document.documentElement.requestFullscreen().catch(function () {});
      else if (!full && document.fullscreenElement) document.exitFullscreen().catch(function () {});
    }
    function close() {
      box.classList.remove('in');
      setTimeout(function () { box.hidden = true; }, 240);
    }
    // The top-bar button says what it will do, and shows the way out after you pick full screen
    function paint() {
      var fb = $('#fullbtn'), on = isFull();
      if (!fb) return;
      $('use', fb).setAttribute('href', on ? '#ph-corners-in' : '#ph-corners-out');
      fb.setAttribute('aria-label', on ? 'Leave full screen' : 'Full screen');
      TIP.set(fb, on ? 'Leave full screen (F11)' : 'Full screen (F11)');
    }
    function pick(full) {
      set(full);
      close();
      if (full) setTimeout(function () {
        var fb = $('#fullbtn');
        fb.classList.remove('flash'); void fb.offsetWidth; fb.classList.add('flash');
        setTimeout(function () { fb.classList.remove('flash'); }, 2600);
        TIP.flash(fb, 'To leave full screen, click here or press F11', 3600);
      }, 900);
      var f = then; then = null;
      if (f) setTimeout(f, 120);
    }
    function ask(f) {
      // Nowhere to go full screen (an old browser): just start
      if (!host && !document.documentElement.requestFullscreen) { f(); return; }
      then = f; back = document.activeElement;
      box.hidden = false;
      $$('.vopt', box).forEach(function (b) { b.classList.toggle('was', !!S.view && (b.dataset.full === '1') === (S.view === 'full')); });
      requestAnimationFrame(function () { box.classList.add('in'); });
      $('.vopt[data-full="' + (isFull() || !S.view ? '1' : '0') + '"]', box).focus();
    }
    function init(h) {
      host = h;
      if (host) {
        // The Welcome app tells the page when F11 changes it, and opens the way you chose last time
        window.oniFullscreen = function (on) { S.view = on ? 'full' : 'window'; save(); paint(); };
        if (S.view === 'full') host.postMessage('fullscreen-on');
      }
      box = el('div', 'vask');
      box.hidden = true;
      box.setAttribute('role', 'dialog'); box.setAttribute('aria-modal', 'true'); box.setAttribute('aria-labelledby', 'vaskt');
      box.innerHTML =
        '<div class="vpanel">' +
          '<h3 id="vaskt">How would you like to see the tour?</h3>' +
          '<p>You can switch any time with the ' + ph('corners-out') + ' button at the top, or <kbd>F11</kbd>.</p>' +
          '<div class="vopts">' +
            '<button class="vopt" type="button" data-full="1"><span class="vpic full"><i></i></span>' +
              '<b>' + ph('corners-out') + 'Full screen</b><small>Just the tour, nothing else on screen. Best for a first look.</small></button>' +
            '<button class="vopt" type="button" data-full="0"><span class="vpic win"><i></i></span>' +
              '<b>' + ph('app-window') + 'In a window</b><small>Keep your desktop around it, to try things as you go.</small></button>' +
          '</div>' +
          '<button class="vcancel" type="button">Not yet</button>' +
        '</div>';
      $('#stage16').appendChild(box);
      $$('.vopt', box).forEach(function (b) { b.addEventListener('click', function () { pick(b.dataset.full === '1'); }); });
      $('.vcancel', box).addEventListener('click', function () { then = null; close(); if (back && back.focus) back.focus({ preventScroll: true }); });
      box.addEventListener('mousedown', function (e) { if (e.target === box) $('.vcancel', box).click(); });
      box.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') { e.preventDefault(); $('.vcancel', box).click(); }
        else if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
          e.preventDefault(); e.stopPropagation();
          var o = $$('.vopt', box), i = o.indexOf(document.activeElement);
          o[(i + (e.key === 'ArrowRight' ? 1 : o.length - 1)) % o.length].focus();
        } else if (e.key === 'Tab') {
          // Keep focus in the question
          var f = $$('button', box), j = f.indexOf(document.activeElement);
          e.preventDefault(); f[(j + (e.shiftKey ? f.length - 1 : 1)) % f.length].focus();
        }
      });
      // "Let's begin" asks first
      var start = $('#s-hello [data-next]');
      if (start) {
        start.removeAttribute('data-next'); start.id = 'startbtn';
        start.addEventListener('click', function () { ask(function () { DECK.next(); }); });
      }
      // The top-bar button keeps the choice up to date
      document.addEventListener('fullscreenchange', function () { if (!host) { S.view = document.fullscreenElement ? 'full' : 'window'; save(); } paint(); });
      setTimeout(paint, 0);
    }
    return { init: init, ask: ask, set: set, isFull: isFull };
  })();

  var DECK = (function () {
    var slides = $$('.slide'), idx = -1, bar = $('#chapters');
    var names = slides.map(function (s) { return s.getAttribute('data-name'); });
    // Old links (welcome '#keys') still land on the right slide
    var OLD = { quick: 'five', workspaces: 'desktops', hero: 'hello' }; // old links, renamed slides
    // Where the big orbit behind the slides sits, per chapter
    var GHOST = { hello: [0, 0, 62, -20, 50, 45], oni: [34, 4, 64, -28, 78, 18], hypr: [-36, 6, 58, 18, 22, 22], dms: [36, -6, 66, -42, 80, 70],
                  safe: [-30, -4, 52, 30, 20, 80], apps: [32, 8, 60, -12, 70, 25], daily: [-34, 2, 62, 40, 30, 30], ready: [0, 0, 48, -60, 50, 50] };
    function chOf(s) { return s.getAttribute('data-ch'); }
    // A chapter you said "I know it" for, on the What you know slide
    function known(ch) { return S.comfort[ch] === 'yes' && !!S.fromKnow[ch]; }
    // One step back or on, jumping over chapters you know (unless you're in one: then it goes slide by slide)
    function step(dir) {
      var here = chOf(slides[idx]), j = idx + dir;
      while (j > 0 && j < slides.length - 1 && chOf(slides[j]) !== here && known(chOf(slides[j]))) j += dir;
      return j;
    }
    // The start of the next chapter you haven't said you know
    function skipTarget() {
      var here = chOf(slides[idx]);
      for (var j = idx + 1; j < slides.length; j++) { var c = chOf(slides[j]); if (c !== here && !known(c)) return j; }
      return -1;
    }
    function names_(list) { return list.length < 2 ? list.join('') : list.slice(0, -1).join(', ') + ' and ' + list[list.length - 1]; }
    // Between the chapter you're in and slide j: the chapters you know that get jumped
    function jumped(j) {
      var out = [];
      for (var k = idx + 1; k < j; k++) { var c = chOf(slides[k]); if (c !== chOf(slides[idx]) && out.indexOf(chName(c).name) < 0) out.push(chName(c).name); }
      return out;
    }
    function paintNav() {
      if (idx < 0) return;
      var s = slides[idx], ch = chOf(s), nb = $('#nextbtn'), sb = $('#skipbtn');
      var n = step(1), t = skipTarget();
      nb.disabled = idx === slides.length - 1;
      $('span', nb).textContent = s.classList.contains('checkslide') && !S.comfort[ch] ? 'Skip' : 'Next';
      var jn = n < slides.length ? jumped(n) : [];
      TIP.set(nb, jn.length ? 'On to ' + chName(chOf(slides[n])).name + '. You know ' + names_(jn) + (jn.length > 1 ? ', so they\'re' : ', so it\'s') + ' skipped (→)' : 'Next (→)');
      TIP.set($('#prevbtn'), 'Back (←)');
      // Skip to: only inside a chapter, and only when it goes further than Next does
      var show = t > 0 && t !== n && ch !== 'hello' && ch !== 'ready';
      sb.hidden = !show;
      if (show) {
        var to = chName(chOf(slides[t])).name, jt = jumped(t).filter(function (x) { return x !== chName(ch).name; });
        $('span', sb).textContent = 'Skip to ' + to;
        sb.dataset.to = t;
        TIP.set(sb, 'Skips the rest of ' + chName(ch).name + (jt.length ? '. You know ' + names_(jt) + (jt.length > 1 ? ', so they\'re' : ', so it\'s') + ' skipped too' : ''));
      }
    }
    function first(ch) { for (var i = 0; i < slides.length; i++) if (chOf(slides[i]) === ch) return names[i]; return names[0]; }

    function buildBar() {
      bar.innerHTML = '';
      CHAPTERS.forEach(function (c) {
        var mine = slides.filter(function (s) { return chOf(s) === c.id; });
        var b = el('button', 'chap', '<span class="cl"><span class="st" aria-hidden="true"></span><b>' + esc(c.name) + '</b></span><span class="pips"></span><span class="tip"></span>');
        b.type = 'button'; b.dataset.ch = c.id;
        b.addEventListener('click', function (e) {
          var pip = e.target.closest('.pip');
          go(pip ? Number(pip.dataset.i) : slides.indexOf(mine[0]));
        });
        var pips = $('.pips', b);
        mine.forEach(function (s) {
          var p = el('span', 'pip'); p.dataset.i = slides.indexOf(s);
          p.title = s.getAttribute('data-title');
          pips.appendChild(p);
        });
        bar.appendChild(b);
      });
      paintBar();
    }
    function paintBar() {
      var here = idx >= 0 ? chOf(slides[idx]) : 'hello';
      $$('.chap', bar).forEach(function (b) {
        var c = b.dataset.ch, v = S.comfort[c];
        b.classList.toggle('here', c === here);
        b.setAttribute('data-comfort', v || '');
        if (c === here) b.setAttribute('aria-current', 'step'); else b.removeAttribute('aria-current');
        $('.st', b).innerHTML = v === 'yes' ? CHECKICON : v === 'no' ? '…' : '';
        var ch = chName(c);
        $('.tip', b).textContent = ch.check ? (v === 'yes' ? 'Comfortable' : v === 'no' ? 'Come back to this' : 'Not checked yet') : ch.name;
        b.setAttribute('aria-label', ch.name + (v === 'yes' ? ', comfortable' : v === 'no' ? ', come back to this' : ''));
      });
      $$('.pip', bar).forEach(function (p) {
        var i = Number(p.dataset.i);
        p.classList.toggle('on', i === idx);
        p.classList.toggle('seen', !!S.seen[names[i]]);
        p.classList.toggle('known', known(chOf(slides[i])));
      });
      paintNav();
    }

    function eyebrows() {
      CHAPTERS.forEach(function (c) {
        var mine = slides.filter(function (s) { return chOf(s) === c.id; });
        mine.forEach(function (s, k) {
          var eb = $('.sh .eyebrow, .lay-center > .eyebrow', s);
          if (eb && !eb.textContent) eb.textContent = c.name + ' · ' + (k + 1) + ' of ' + mine.length;
        });
      });
    }

    function go(i, opts) {
      opts = opts || {};
      if (i < 0 || i >= slides.length || i === idx) return;
      var prev = idx;
      idx = i;
      slides.forEach(function (s, k) {
        s.classList.toggle('on', k === i);
        s.classList.toggle('before', k < i);
        s.inert = k !== i;
        if (k === i) s.removeAttribute('aria-hidden'); else s.setAttribute('aria-hidden', 'true');
      });
      var s = slides[i], name = names[i], ch = chOf(s);
      if (i) S.slide = name;   // opening on the first slide keeps the place to pick up at
      S.seen[name] = 1; save();
      try { history.replaceState(null, '', '#' + name); } catch (e) { /* file:// in some engines */ }
      document.title = (i ? s.getAttribute('data-title') + ' · ' : '') + 'Welcome to Oni Blue';
      paintBar();
      $('#count').textContent = (i + 1) + ' / ' + slides.length;
      $('#prevbtn').disabled = i === 0;
      if (i > 0) $('#keyhint').classList.add('gone');
      COLORS.visible(name === 'colors');
      HINT.show(name, s);
      SKY.go(i);
      var g = GHOST[ch] || GHOST.hello, root = document.documentElement.style;
      root.setProperty('--gx', g[0] + 'vw'); root.setProperty('--gy', g[1] + 'vh');
      root.setProperty('--grx', g[2] + 'deg'); root.setProperty('--grz', g[3] + 'deg');
      $('#sky').style.setProperty('--nx', g[4] + '%'); $('#sky').style.setProperty('--ny', g[5] + '%');
      if (prev >= 0 && !opts.nofocus) {
        var h = $('h1, h2', s);
        if (h) setTimeout(function () { if (idx === i) h.focus({ preventScroll: true }); }, 60);
      }
    }
    function next() { go(step(1)); }
    function back() { go(step(-1)); }
    function byName(n) { var i = names.indexOf(n); return i < 0 ? names.indexOf(OLD[n]) : i; }

    // Keys: arrows, Page Up/Down, Home/End. Never while a demo, field or tab list has them.
    document.addEventListener('keydown', function (e) {
      if (e.defaultPrevented || e.ctrlKey || e.altKey || e.metaKey) return;
      var t = e.target;
      if (t.closest && t.closest('input, textarea, select, [contenteditable], [role="application"], [role="tablist"], .kb, .picker, .pop.open, .vask')) return;
      var k = e.key;
      if (k === 'ArrowRight' || k === 'PageDown') { e.preventDefault(); next(); }
      else if (k === 'ArrowLeft' || k === 'PageUp') { e.preventDefault(); back(); }
      else if (k === 'Home') { e.preventDefault(); go(0); }
      else if (k === 'End') { e.preventDefault(); go(slides.length - 1); }
    });
    // Anything with data-go jumps to that slide; data-next goes on
    document.addEventListener('click', function (e) {
      var g = e.target.closest('[data-go]');
      if (g) { var i = byName(g.getAttribute('data-go')); if (i >= 0) go(i); return; }
      if (e.target.closest('[data-next]')) next();
    });
    $('#prevbtn').addEventListener('click', back);
    $('#nextbtn').addEventListener('click', next);
    $('#skipbtn').addEventListener('click', function () { var t = Number($('#skipbtn').dataset.to); if (t > 0) go(t); });
    window.addEventListener('hashchange', function () { var i = byName(location.hash.slice(1)); if (i >= 0) go(i); });

    function fit() {
      var k = Math.min(innerWidth / 1600, innerHeight / 900);
      document.documentElement.style.setProperty('--k', k.toFixed(4));
    }
    window.addEventListener('resize', fit);

    return {
      init: function () {
        fit(); buildBar(); eyebrows(); eyebrowIcons();
        var start = byName(location.hash.slice(1));
        go(start >= 0 ? start : 0, { nofocus: true });
      },
      go: go, next: next, first: first, bar: paintBar, byName: byName,
      cur: function () { return slides[idx]; },
      idx: function () { return idx; }
    };
  })();

  /* ------------------------------------------------------- the deck's buttons */
  function initDeckUI() {
    // Coming from: pick, a little bounce, then on to the next slide
    $$('#paths .path').forEach(function (b) {
      b.addEventListener('click', function () {
        setPath(b.dataset.path);
        b.classList.remove('picked'); void b.offsetWidth; b.classList.add('picked');
        later(function () { if (DECK.cur().id === 's-from') DECK.next(); }, 650);
      });
    });
    // Welcome back: the hello slide offers the slide you were on
    var last = S.slide, ri = last ? DECK.byName(last) : -1;
    if (ri > 1) {
      var rb = $('#resumebtn');
      rb.hidden = false;
      rb.textContent = 'Pick up at “' + $$('.slide')[ri].getAttribute('data-title') + '”';
      rb.addEventListener('click', function () { VIEW.ask(function () { DECK.go(ri); }); });
      var wb = $('#welcomeback'); wb.hidden = false; wb.textContent = 'Welcome back.';
    }
    // Start over
    var pop = $('#resetpop');
    $('#resetbtn').addEventListener('click', function (e) { e.stopPropagation(); pop.classList.toggle('open'); if (pop.classList.contains('open')) $('#resetno').focus(); });
    $('#resetno').addEventListener('click', function () { pop.classList.remove('open'); $('#resetbtn').focus(); });
    document.addEventListener('click', function (e) { if (!pop.contains(e.target) && e.target !== $('#resetbtn')) pop.classList.remove('open'); });
    pop.addEventListener('keydown', function (e) { if (e.key === 'Escape') { pop.classList.remove('open'); $('#resetbtn').focus(); } });
    $$('[data-reset]').forEach(function (b) {
      b.addEventListener('click', function () {
        var keep = { theme: S.theme, view: S.view };   // the window stays as it is, so its button must too
        try { localStorage.setItem(STORE, JSON.stringify(keep)); } catch (e) { /* private mode */ }
        location.hash = '';
        location.reload();
      });
    });
    // Full screen, and Close inside the Welcome app (it gives the page window.oniDefaults)
    // In the Welcome app, the window itself goes full screen and closes (it listens for 'oni')
    var host = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.oni;
    function closeGuide() { if (host) host.postMessage('close'); else window.close(); }
    var fb = $('#fullbtn');
    if (!host && !document.documentElement.requestFullscreen) fb.hidden = true;
    VIEW.init(host);
    fb.addEventListener('click', function () {
      VIEW.set(!VIEW.isFull());
    });
    if (window.oniDefaults) {
      var cb = $('#closebtn'); cb.hidden = false;
      cb.addEventListener('click', closeGuide);
    }
    $('#donebtn').addEventListener('click', function () {
      if (window.oniDefaults) closeGuide(); else DECK.go(0);
    });
    // Quickshell: point at a layer
    var Q = {
      hypr: ['Hyprland, at the bottom', 'It draws the windows themselves and moves them around. You met it a moment ago.'],
      qs: ['Quickshell, in the middle', 'A toolkit for building the things around windows: bars, menus, pop-ups. DMS is built with it. On your desktop it just runs; you never open it.'],
      dms: ['DMS, on top', 'The shell you actually use: the bar, launcher, dock, notifications, quick settings and settings app. Change anything in DMS Settings.'],
      plug: ['Plugins', 'Small add-ons for DMS. Oni Blue brings a few, like Wisp, the emoji picker and the color picker. Turn them on and off in DMS Settings → Plugins.']
    };
    var qi = $('#qinfo'), qcur = null, qkept = 'qs';
    function q(k) {
      if (k === qcur) return;
      qcur = k;
      $$('#qplanes .qp').forEach(function (p) { p.classList.toggle('on', p.dataset.q === k); });
      qi.innerHTML = '<h3>' + esc(Q[k][0]) + '</h3><p>' + esc(Q[k][1]) + '</p>' +
        (k === 'qs' && curPath() === 'linux' ? '<p style="margin-top:8px">For the curious: it\'s a QtQuick (QML) shell toolkit, and DMS is a full shell written for it.</p>' : '');
    }
    $$('#qplanes .qp').forEach(function (p) {
      p.addEventListener('mouseenter', function () { q(p.dataset.q); });
      p.addEventListener('focus', function () { qkept = p.dataset.q; q(qkept); });
      p.addEventListener('click', function () { qkept = p.dataset.q; q(qkept); });
    });
    $('#qplanes').addEventListener('mouseleave', function () { q(qkept); });
    REDRAW.push(function () { var k = qcur || 'qs'; qcur = null; q(k); });
    q('qs');
  }

  /* ----------------------------------------------------------------- go */
  showFor();
  if (S.path) {
    $$('#paths .path').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.path === S.path)); });
    pathButton(S.path);
  }
  renderCombos(document);
  initMarks();
  initPieces();
  FROM.init();
  TILE.init();
  initTitlebars();
  COLORS.init();
  COLORS.follow();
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
  $$('.reveal').forEach(function (r) { r.classList.add('in'); });
  REDRAW.push(initSuper());
  REDRAW.push(initKnow());
  REDRAW.push(drawChecks);
  TIP.init();
  initDeckUI();
  initIcons();
  FIND.init();
  initTilt();
  DECK.init();
  drawChecks();
  drawMap();
  tickClocks();
  setInterval(tickClocks, 30000);
})();
