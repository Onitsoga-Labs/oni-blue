# Maintaining Oni Blue: read the guide, then check it still applies

Owner rule (2026-11-28): every moving part has notes on how to update it.
`docs/MAINTAINING.md` is the source of truth. These skills hold the steps:

- `oni-update-hyprbars`: Hyprland changed, or the title bar patches or buttons.
- `oni-update-dms`: a new DMS version, or a new DMS setting or policy key.
- `oni-dms-plugins`: making or changing one of our DMS plugins (Wisp, Title bars and the rest).
- `oni-installer-iso`: the live installer, `scripts/make-iso.sh`, the wizard.

**Things update all the time.** These rules, skills and docs can be out of date. Before
you act on a step, check it against what's there now: the file it names, the upstream
source, the version in the image. If a step is wrong, do the right thing. Then fix
`docs/MAINTAINING.md` and the skill in the same change, and say so in your handoff.

When you add a new moving part, add its section to `docs/MAINTAINING.md` in the same
commit.
