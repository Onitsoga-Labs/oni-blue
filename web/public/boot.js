// Runs before the page paints: this visit's look, chosen the way the desktop chooses it.
// The wallpaper follows light or dark and changes every few minutes (<html data-minutes>,
// read from the OS's own setting at build). Quick settings in the bar can pin a wallpaper,
// a mode, the windows' opacity and the frost. Those choices stay in this browser
// (localStorage); nothing is sent anywhere. site.js calls window.oniLook to change them.
(() => {
  const root = document.documentElement;
  root.classList.add('js');
  const KEY = 'oni-blue-look';
  const light = matchMedia('(prefers-color-scheme: light)');
  const read = () => { try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; } };
  /** The look with `change` merged in. `dry` only works it out, without saving or showing it. */
  window.oniLook = (change, dry) => {
    let saved = read();
    if (change) {
      saved = { ...saved, ...change };
      for (const k of Object.keys(saved)) if (saved[k] == null) delete saved[k];
    }
    const walls = root.dataset.walls.split(' ');
    const mode = saved.mode || (light.matches ? 'light' : 'dark');
    const wall = saved.wall || walls[Math.floor(Date.now() / 60000 / (Number(root.dataset.minutes) || 15)) % walls.length];
    const width = Math.max(innerWidth, innerHeight * 16 / 9) * (devicePixelRatio || 1) > 1500 ? 2560 : 1440;
    const look = {
      mode, wall, url: `/os-walls/oni-blue-${wall}-${mode}-${width}.webp`,
      pinnedMode: saved.mode ?? null, pinnedWall: saved.wall ?? null,
      alpha: Number(saved.alpha ?? root.dataset.alpha), frost: saved.frost ?? null,
    };
    if (dry) return look;
    if (change) { try { localStorage.setItem(KEY, JSON.stringify(saved)); } catch { /* private window */ } }
    if (saved.mode) root.dataset.theme = saved.mode; else delete root.dataset.theme;
    root.dataset.mode = mode;
    root.style.setProperty('--wall', `url(${look.url})`);
    root.style.setProperty('--win-alpha', `${look.alpha}%`);
    if (look.frost != null) root.style.setProperty('--frost', `${look.frost}px`); else root.style.removeProperty('--frost');
    return look;
  };
  window.oniLook();
})();
