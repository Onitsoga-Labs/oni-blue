// Runs before the page paints: light or dark (the visitor's system, or the one picked in
// the bar's quick settings, kept in this browser only) and the first section's wallpaper.
// <html data-walls> lists one wallpaper per section (lib/walls.js); site.js changes it as
// you scroll. window.oniLook changes the mode, window.oniWall names a wallpaper's file.
(() => {
  const root = document.documentElement;
  root.classList.add('js');
  // If site.js never runs, the download wizard shows all its steps at once (site.css). If it
  // never set up the first page (a missing file, an error), js-failed shows every section
  // that waits for it and hides the controls that need it, so the page isn't left empty
  setTimeout(() => {
    root.classList.add('js-late');
    if (!window.oniSite) root.classList.add('js-failed');
  }, 4000);
  const KEY = 'oni-blue-look';
  const light = matchMedia('(prefers-color-scheme: light)');
  const read = () => { try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; } };
  const width = () => (Math.max(innerWidth, innerHeight * 16 / 9) * (devicePixelRatio || 1) > 1500 ? 2560 : 1440);
  /** Oni Blue's own wallpapers come in a dark and a light version; the colorful ones suit both */
  window.oniWall = (name, mode) => (name.startsWith('oni-blue-') ? `/os-walls/${name}-${mode}-${width()}.webp` : `/os-walls/${name}-${width()}.webp`);
  /** The look with `change` merged in. `dry` only works it out, without saving or showing it. */
  window.oniLook = (change, dry) => {
    const saved = change === undefined || change === null ? read() : { mode: change.mode ?? null };
    if (!saved.mode) delete saved.mode;
    const mode = saved.mode || (light.matches ? 'light' : 'dark');
    const look = { mode, pinnedMode: saved.mode ?? null };
    if (dry) return look;
    if (change) { try { localStorage.setItem(KEY, JSON.stringify(saved)); } catch { /* private window */ } }
    if (saved.mode) root.dataset.theme = saved.mode; else delete root.dataset.theme;
    root.dataset.mode = mode;
    return look;
  };
  // Arriving from another page of the site: the bar and dock were already there, so
  // they don't fly in again (site.css → Moving between pages)
  try { if (new URL(document.referrer).origin === location.origin) root.classList.add('arrived'); } catch { /* no referrer */ }
  const look = window.oniLook();
  root.style.setProperty('--wall', `url(${window.oniWall(root.dataset.walls.split(' ')[0], look.mode)})`);
})();
