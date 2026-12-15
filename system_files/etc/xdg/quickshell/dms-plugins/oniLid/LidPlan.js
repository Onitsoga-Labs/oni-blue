.pragma library

// What to do with the laptop's own screen, from `hyprctl -j monitors all` and the lid.
// Pure, so scripts/test-lid.js can check every case without a laptop.
//   mons:   the monitors, as hyprctl gives them
//   closed: the lid is closed
//   ours:   what this plugin did before: { off: [names], disabled: [names] }
//   first:  the first look since the plugin started (after a crash we don't know what we did)
//   idleOff: DMS's idle timer has every screen off right now
// Returns { disable, off, on: [names], reload: bool, ours }.

function isPanel(name) {
    return /^(eDP|LVDS|DSI)/.test(name || "");   // DMS's test for a laptop's own screen
}

function plan(mons, closed, ours, first, idleOff) {
    const off = (ours && ours.off) || [];
    const dis = (ours && ours.disabled) || [];
    const res = { disable: [], off: [], on: [], reload: false, ours: { off: off.slice(), disabled: dis.slice() } };
    if (!Array.isArray(mons))
        return res;

    const isMirror = m => !!m.mirrorOf && m.mirrorOf !== "none";
    const mirrored = mons.filter(isMirror).map(m => String(m.mirrorOf));
    // A panel another screen mirrors stays as it is: turning it off would blank that screen too
    const panels = mons.filter(m => isPanel(m.name) && mirrored.indexOf(String(m.id)) < 0 && mirrored.indexOf(m.name) < 0);
    if (!panels.length)
        return res;
    const others = mons.filter(m => !isPanel(m.name) && !m.disabled && !isMirror(m) && !/^(HEADLESS|FALLBACK)/.test(m.name));
    const add = (list, n) => { if (list.indexOf(n) < 0) list.push(n); };
    const drop = (list, n) => { const i = list.indexOf(n); if (i >= 0) list.splice(i, 1); };

    // Closed, with another screen: take the panel away, so windows and the pointer move over
    if (closed && others.length) {
        for (const p of panels) {
            if (p.disabled)
                continue;
            res.disable.push(p.name);
            add(res.ours.disabled, p.name);
            drop(res.ours.off, p.name);
        }
        return res;
    }

    // A panel we took away comes back (lid open, or the other screen left): a reload brings
    // back the person's own monitor rules. The next look turns it dark if the lid is still
    // closed. After a crash (first), any disabled panel: otherwise there may be no screen at all.
    if (panels.some(p => p.disabled && (dis.indexOf(p.name) >= 0 || first))) {
        res.reload = true;
        res.ours.disabled = [];
        return res;
    }

    // Closed, no other screen: the panel stays (apps and the lock screen need a screen), dark
    if (closed) {
        for (const p of panels) {
            if (p.disabled || !p.dpmsStatus)
                continue;
            res.off.push(p.name);
            add(res.ours.off, p.name);
        }
        return res;
    }

    // Open: light up what we turned off. Not while DMS's idle timer has every screen off
    // (it wakes them all on the next key press).
    for (const p of panels) {
        if (!p.disabled && !p.dpmsStatus && (off.indexOf(p.name) >= 0 || first) && !idleOff)
            res.on.push(p.name);
    }
    res.ours.off = [];
    return res;
}
