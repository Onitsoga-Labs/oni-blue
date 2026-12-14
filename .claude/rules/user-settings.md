# Defaults are set once; user changes always win

Owner rule (2026-11-28): Oni Blue sets things up nicely once, then never takes them back.
An update must never undo a choice the user made: Helium styles, terminal configs, DMS
settings, the default browser, anything.

When you add or change a default, pick one of these two shapes:

1. **Seed once, into the user's home.** Put it in `/etc/skel` (copied when the account
   is made), or write it from a first-login step that runs only when the file or profile
   doesn't exist yet. Never rewrite it later. Examples: Ghostty, kitty, DMS settings,
   Helium's starting Preferences (written only for a new profile).
2. **System default the user can override.** It lives in `/usr` and updates with the OS,
   but the user's own setting always loads after it and wins. Examples: Hyprland defaults
   in `/usr/share/oni-blue/hypr` load before DMS's files and `hyprland.lua`; the starship
   prompt is used only while `~/.config/starship.toml` doesn't exist; fish aliases are in
   `vendor_conf.d`, before the user's `config.fish`.

Never:
- Run something at every login or update that writes into `~/.config`, a browser
  profile or any user file, unless the user asked for it (a button or `ujust` command).
- Re-apply our numbers at runtime over a setting the user can change (the glass button
  only switches its own rules; it doesn't set opacity).
- Let a repair or re-run (`ujust install-helium`) reset a choice the user made since.

## Privacy: the user chooses

Owner rule (2026-11-29): nothing privacy-related is on or pre-selected by default. That
covers location, sending data to a service, tracking and sharing. Ask the user instead
(like the installer's Privacy screen), or leave it off with an obvious setting. One
exception, the owner's call (2026-11-29): the installer's weather question starts on
"Find my city once" (looked up once, only when the person clicks "Find my city now" (owner, 2026-12-02), then nothing follows you; was "Use my location" until 2026-12-01). Its sharing switches stay off. Other defaults (look, convenience, speed) may be automatic or
pre-selected. When unsure whether something is privacy-related, ask the owner first.

Document new defaults in the "Your settings are yours" table in docs/FEATURES.md.

## Privacy in setup: always visible

Owner rule (2026-11-29): the person always knows where privacy is touched. In the
installer (and any later setup screen, such as first login):

- Every choice that sends something off the computer, uses location, signs in to an
  account or is seen by others on the network gets a `PrivacyNote` (the blue PRIVACY
  tag and one line: who gets what). Same look everywhere, next to the choice.
- Using a device locally, with nothing leaving the computer, is not one (owner,
  2026-12-04): the installer's Wi-Fi QR scan uses the camera with no `PrivacyNote`
  and isn't on the Privacy screen.
- The Privacy screen lists every such choice from the other screens, with what was
  picked and a Change button (`privacyElsewhere` in `shell.qml`). `installer/build.sh`
  fails if a screen has a `PrivacyNote` but isn't on that list.
- Nothing privacy-related starts picked (rule above). `ujust privacy` shows each one later.
- Adding, changing or removing such a choice: update its note, `privacyElsewhere`,
  `ujust privacy` and docs/MAINTAINING.md → Privacy defaults in the same change.

