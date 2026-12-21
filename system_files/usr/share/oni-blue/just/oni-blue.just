# Oni Blue helpers. Run `ujust <name>`, for example `ujust check-health`.
set shell := ["bash", "-cu"]

# Show every command
default:
    @/usr/bin/just --justfile {{justfile()}} --list --list-heading $'ONI BLUE commands (run: ujust <name>):\n'

# Update everything now: the system (applies on restart), apps and Homebrew tools
update:
    #!/bin/bash
    set -u
    # Which version comes: the image's own version label, read from its registry (rpm-ostree
    # doesn't say). Only words: the upgrade below runs the same either way, since it also
    # updates packages you added. Offline, or another kind of image: no version, as before.
    st=$(rpm-ostree status --json 2>/dev/null)
    now=$(jq -r '[.deployments[] | select(.booted)][0].version // empty' <<<"$st" 2>/dev/null)
    ready=$(jq -r '[.deployments[] | select(.staged)][0].version // empty' <<<"$st" 2>/dev/null)
    origin=$(jq -r '.deployments[0]."container-image-reference" // empty' <<<"$st" 2>/dev/null)
    case "$origin" in
        *docker://*) ref="docker://${origin#*docker://}" ;;
        ostree-unverified-registry:*) ref="docker://${origin#ostree-unverified-registry:}" ;;
        *) ref="" ;;
    esac
    new=""
    [ -z "$ref" ] || new=$(timeout 30 skopeo inspect --no-tags "$ref" 2>/dev/null | jq -r '.Labels["org.opencontainers.image.version"] // empty' 2>/dev/null)
    if [ -z "$new" ]; then echo "System…${now:+ (you run Oni Blue $now)}"
    elif [ "$new" = "$now" ]; then echo "System: you run the newest Oni Blue, $now. Checking for other updates…"
    elif [ "$new" = "$ready" ]; then echo "System: Oni Blue $new is already downloaded (you run ${now:-?}). Checking for other updates…"
    else echo "System: downloading Oni Blue $new (you run ${now:-?})…"; fi
    { /usr/libexec/oni-blue/rpm-ostree-idle && rpm-ostree upgrade; } || true
    echo "Apps…";     flatpak update -y --noninteractive || true
    if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
        if [ -O /home/linuxbrew/.linuxbrew ]; then echo "Homebrew…"; /home/linuxbrew/.linuxbrew/bin/brew upgrade || true
        else echo "Homebrew: skipped. It belongs to the account $(stat -c %U /home/linuxbrew/.linuxbrew) and updates itself every few hours."; fi
    fi
    ready=$(rpm-ostree status --json 2>/dev/null | jq -r '[.deployments[] | select(.staged)][0].version // empty' 2>/dev/null)
    if [ -n "$ready" ]; then echo; echo "Oni Blue $ready is ready. It switches over when you restart (what's new in it: ujust whats-new)."
    elif rpm-ostree status | grep -q staged; then echo; echo "A new system version is ready. It switches over when you restart."; fi

# What changed in Oni Blue: this version, and an update waiting for a restart
whats-new:
    @/usr/libexec/oni-blue/whats-new print

# shortcut: kept only for installs made before 2026-12-02, delete when none are left
# Remove Helium (installed by Oni Blue before 2026-12-02). Your profiles stay
remove-helium:
    #!/usr/bin/env bash
    set -u
    BREW=/home/linuxbrew/.linuxbrew/bin/brew
    D="${XDG_DATA_HOME:-$HOME/.local/share}"
    if [ -x "$BREW" ] && "$BREW" list --cask helium-browser >/dev/null 2>&1; then
        HOMEBREW_NO_ENV_HINTS=1 "$BREW" uninstall --cask helium-browser || exit 1
    fi
    rm -f "$D/applications/helium.desktop" "$D/icons/hicolor/256x256/apps/helium.png"
    update-desktop-database "$D/applications" 2>/dev/null || true
    # Links set to open straight in Helium would go nowhere: send them to the picker
    if [ "$(xdg-settings get default-web-browser 2>/dev/null)" = helium.desktop ]; then
        xdg-settings set default-web-browser oni-browser-picker.desktop
        xdg-mime default oni-browser-picker.desktop x-scheme-handler/http x-scheme-handler/https text/html
    fi
    echo "Helium is removed. Its updates stop, and nothing puts it back."
    echo "Your Helium profiles are still in ~/.config/net.imput.helium: delete that folder to remove them too."

# shortcut: kept only for installs made before 2026-12-02, delete when none are left
# Remove Thorium (installed by Oni Blue before 2026-12-02). Your profiles stay
remove-thorium:
    #!/usr/bin/env bash
    set -u
    D="${XDG_DATA_HOME:-$HOME/.local/share}"
    S="${XDG_STATE_HOME:-$HOME/.local/state}/oni-blue"
    rm -f "$HOME/Applications/Thorium.AppImage" "$HOME/Applications/Thorium.AppImage.part" "$S/thorium-version"
    rm -f "$D/applications/thorium-browser.desktop" "$D/icons/hicolor/256x256/apps/thorium-browser.png"
    update-desktop-database "$D/applications" 2>/dev/null || true
    echo "Thorium is removed. Its daily update check stops, and nothing puts it back."
    echo "Your Thorium profiles are still in ~/.config/thorium: delete that folder to remove them too."

# shortcut: kept only for installs made before 2026-12-02, delete when none are left
# Remove Google Chrome (installed by Oni Blue before 2026-12-02). Your profiles stay
remove-chrome:
    /usr/libexec/oni-blue/vendor-browser-user remove chrome

# shortcut: kept only for installs made before 2026-12-02, delete when none are left
# Remove Microsoft Edge (installed by Oni Blue before 2026-12-02). Your profiles stay
remove-edge:
    /usr/libexec/oni-blue/vendor-browser-user remove edge

# shortcut: kept only for installs made before 2026-12-02, delete when none are left
# Remove Vivaldi (installed by Oni Blue before 2026-12-02). Your profiles stay
remove-vivaldi:
    /usr/libexec/oni-blue/vendor-browser-user remove vivaldi

# shortcut: kept only for installs made before 2026-12-02, delete when none are left
# Chrome, Edge and Vivaldi from their makers: version, last update check, last error
browsers:
    /usr/libexec/oni-blue/vendor-browser-user status

# "on" also keeps the picker as the default when a browser makes itself the default;
# "off" lets the default change (the picker's "Keep the picker as the default browser").
# Links: ask which browser and profile (on), or always open GNOME Web (off)
browser-picker state="on":
    #!/usr/bin/env bash
    picker=/usr/libexec/oni-blue/browser-picker
    case "{{state}}" in
      on)  app=oni-browser-picker.desktop; keep=true; msg="Links now ask which browser and profile (only when there's a choice). A browser that makes itself the default goes first in the picker." ;;
      off) app=org.gnome.Epiphany.desktop; keep=false; msg="Links now open straight in GNOME Web." ;;
      *)   echo "Use: ujust browser-picker on|off"; exit 1 ;;
    esac
    # Off: let go first, or the picker would take links straight back
    [ "$keep" = false ] && "$picker" --set keep_default false
    xdg-settings set default-web-browser "$app"
    xdg-mime default "$app" x-scheme-handler/http x-scheme-handler/https text/html
    [ "$keep" = true ] && "$picker" --set keep_default true
    echo "$msg"

# Plugins from the DMS plugin browser. Off at first: only Oni Blue's own plugins load
# (they live in /etc/xdg/quickshell/dms-plugins and update with the system).
# "on" lets you browse and add any plugin; "off" goes back.
# DMS plugin browser: on or off (your choice is kept)
dms-plugins state="on":
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      on)  v=false; msg="The DMS plugin browser is on. Plugins you add go in ~/.config/dms/plugins." ;;
      off) v=true;  msg="Only ONI BLUE's own plugins load now." ;;
      *)   echo "Use: ujust dms-plugins on|off"; exit 1 ;;
    esac
    # /etc/dms/cli-policy.json wins over our default in /usr/share/dms/cli-policy.json
    printf '{\n  "policy_version": 1,\n  "disable_user_plugins": %s,\n  "disable_registries": %s\n}\n' "$v" "$v" \
      | sudo sh -c 'mkdir -p /etc/dms && cat > /etc/dms/cli-policy.json'
    systemctl --user restart dms.service 2>/dev/null || true
    echo "$msg"

# Oni Blue's launcher (oni) or DMS's own (dms): the Launcher plugin, the dock button and
# the launcher keys (Super, Super+Space, Super+R, Super+.) in ~/.config/hypr/dms/binds.lua.
# Only those four lines change, and only while they're as Oni Blue or DMS wrote them;
# the rest of the file stays yours. New accounts start with Oni Blue's launcher.
# Launcher: oni or dms (your choice is kept)
launcher state="oni":
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      oni|dms) ;;
      *) echo "Use: ujust launcher oni|dms"; exit 1 ;;
    esac
    if ! dms ipc call plugins status oniLauncher >/dev/null 2>&1; then
        echo "DMS isn't running. Log in to the desktop and run this again."; exit 1
    fi
    f="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/dms/binds.lua"
    if [ -f "$f" ]; then
        python3 - "$f" "{{state}}" <<'PY'
    import sys
    path, want = sys.argv[1], sys.argv[2]
    pairs = [
        ('hl.bind("SUPER + Super_L", hl.dsp.exec_cmd("dms ipc call spotlight toggle")',
         'hl.bind("SUPER + Super_L", hl.dsp.exec_cmd("oni-launcher toggle")'),
        ('hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("dms ipc call spotlight toggle")',
         'hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("oni-launcher toggle")'),
        ('hl.bind("SUPER + R", hl.dsp.exec_cmd("dms ipc call spotlight toggle")',
         'hl.bind("SUPER + R", hl.dsp.exec_cmd("oni-launcher run")'),
        ('hl.bind("SUPER + period", hl.dsp.exec_cmd("dms ipc call spotlight toggleQuery \':\'")',
         'hl.bind("SUPER + period", hl.dsp.exec_cmd("oni-launcher emoji")'),
    ]
    lines = open(path).read().split("\n")
    changed = 0
    for n, line in enumerate(lines):
        for dms, oni in pairs:
            old, new = (dms, oni) if want == "oni" else (oni, dms)
            if line.startswith(old):
                lines[n] = new + line[len(old):]
                changed += 1
    if changed:
        open(path, "w").write("\n".join(lines))
    print(f"Keys: {changed} line(s) changed in {path}.")
    PY
    fi
    if [ "{{state}}" = oni ]; then
        dms ipc call plugins enable oniLauncher >/dev/null
        for _ in $(seq 20); do
            dms ipc call oniLauncher status >/dev/null 2>&1 && break
            sleep 0.25
        done
        dms ipc call oniLauncher dock oni >/dev/null
        msg="ONI BLUE's launcher is on: the keys and the dock button open it."
    else
        dms ipc call oniLauncher dock dms >/dev/null 2>&1 || true
        dms ipc call plugins disable oniLauncher >/dev/null
        msg="DMS's launcher is back: the keys and the dock button open it. ujust launcher oni switches again."
    fi
    hyprctl reload >/dev/null 2>&1 || true
    echo "$msg"

# Location, Fedora's install count, Homebrew analytics and the Wi-Fi sign-in check.
# All off unless you turned them on in the installer's Privacy screen or here.
# What this PC shares, and how to change it
privacy:
    #!/usr/bin/env bash
    set -u
    state() { if "$@" >/dev/null 2>&1; then echo "on "; else echo "off"; fi; }
    agent="$HOME/.config/autostart/geoclue-demo-agent.desktop"
    loc=$(state sh -c "test -f '$agent' && ! grep -q '^Hidden=true' '$agent'")
    cnt=$(state systemctl -q is-enabled rpm-ostree-countme.timer)
    cfg=/home/linuxbrew/.linuxbrew/Homebrew/.git/config
    if [ -f "$cfg" ]; then
        brew=$(state sh -c "[ -z \"\${HOMEBREW_NO_ANALYTICS:-}\" ] && [ \"\$(git config --file '$cfg' --get homebrew.analyticsdisabled)\" != true ]")
    else
        brew=$(state test -e /etc/oni-blue/homebrew-analytics-on)
    fi
    net=$(state sh -c "busctl get-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager org.freedesktop.NetworkManager ConnectivityCheckEnabled | grep -q true")
    echo "What this PC shares. Each is off unless you turned it on."
    echo
    echo "  $loc  Location for apps (GeoClue)     ujust location on|off"
    echo "  $cnt  Fedora's weekly install count   ujust countme on|off"
    echo "  $brew  Homebrew analytics              brew analytics on|off"
    echo "  $net  Wi-Fi sign-in check             ujust connectivity-check on|off"
    # Left only on PCs that still have an ArtCraft app (flatpak-install removed the rest)
    if flatpak remotes --system --columns=name 2>/dev/null | grep -qx artcraft-oci; then
        echo "  on   ArtCraft's source in Bazaar (getartcraft.com)  ujust artcraft off"
    fi
    # GNOME Web's search suggestions: each letter typed in its address bar goes to the search engine
    # (the Flatpak's own settings file; no line there means its default, on)
    if flatpak info org.gnome.Epiphany >/dev/null 2>&1; then
        sug=$(state sh -c "! grep -qx 'use-search-suggestions=false' ~/.var/app/org.gnome.Epiphany/config/glib-2.0/settings/keyfile 2>/dev/null")
        echo "  $sug  GNOME Web search suggestions    GNOME Web -> Settings"
    fi
    # shortcut: kept only for installs made before 2026-12-02, delete when none are left
    # Chrome, Edge, Vivaldi installed by Oni Blue before: each asks its maker's server daily for updates
    vb=$(/usr/libexec/oni-blue/vendor-browser status --json 2>/dev/null | jq -r '[.[] | select(.installed) | .name] | join(", ")')
    if [ -n "$vb" ]; then
        echo "  on   Daily update check at the maker: $vb   ujust browsers"
    fi
    # The launcher's web search: sends what you typed to the engine you picked, on Enter
    # (asked of the running plugin; off when the launcher plugin is off)
    lw=$(oni-launcher status 2>/dev/null | jq -r 'if .webSearch == true then .webEngine else "" end' 2>/dev/null || true)
    if [ -n "$lw" ]; then
        echo "  on   Launcher web search ($lw)    DMS Settings -> Plugins -> Oni Launcher"
    else
        echo "  off  Launcher web search             DMS Settings -> Plugins -> Oni Launcher"
    fi
    # Mail and map links: a site gets the link only once one is picked (else a click asks)
    for t in mailto geo; do
        d=$(xdg-mime query default "x-scheme-handler/$t" 2>/dev/null)
        case "$d" in ""|oni-web-ask.desktop) echo "  off  $t links: ask each time          DMS Settings -> Default apps" ;;
                     *) echo "  on   $t links open with ${d%.desktop}   DMS Settings -> Default apps" ;; esac
    done
    echo
    # Your Style app: one file from GitHub, only when "Check for newer presets" is pressed
    if [ -f "${XDG_DATA_HOME:-$HOME/.local/share}/oni-blue/presets/presets.json" ]; then
        echo "Your Style: newer presets were downloaded from GitHub when you pressed Check for newer presets. GitHub saw your internet address then, as any website does."
    else
        echo "Your Style: nothing downloaded. Check for newer presets in the Your Style app asks GitHub, only when you press it."
    fi
    se="$HOME/.local/state/dms/session.json"
    nl() { jq -r "$1" "$se" 2>/dev/null; }
    if [ "$(jq -r '.weatherEnabled // true' "$HOME/.config/dms/settings.json" 2>/dev/null)" = false ]; then
        echo "Weather: off. (Setup leaves it off unless you pressed Find my city now or typed a city.)"
    elif [ "$(jq -r '.useAutoLocation // false' "$HOME/.config/dms/settings.json" 2>/dev/null)" = true ]; then
        echo "Weather: Auto location is on: DMS asks GeoClue or ip-api.com where you are, and Open-Meteo for the forecast."
    else
        echo "Weather: for $(nl '.weatherLocation // "?"') (set in setup or by you). Setup looked it up once, only if you pressed Find my city now. Only that place goes to Open-Meteo for the forecast."
    fi
    echo "  Change it: DMS Settings -> Weather."
    if [ "$(nl '.nightModeEnabled // false')" != true ]; then
        echo "Night light: off."
    elif [ "$(nl '.nightModeAutoEnabled // false')" != true ]; then
        echo "Night light: on all the time. Uses no location."
    elif [ "$(nl '.nightModeAutoMode // "time"')" != location ]; then
        echo "Night light: by the clock (18:00 to 06:00 unless you changed it). Uses no location."
    elif [ "$(nl '.nightModeUseIPLocation // false')" = true ]; then
        echo "Night light: follows the sun. Use IP Location is on: DMS asks ip-api.com, by your internet address."
    else
        echo "Night light: follows the sun at the place in its settings (from setup, or yours). Worked out here, nothing sent."
    fi
    echo "  Change it: DMS Settings -> Displays -> Gamma control."

# Every 5 minutes, NetworkManager asks fedoraproject.org whether the internet works, so
# apps notice Wi-Fi sign-in pages (hotels, cafés). Off on Oni Blue unless you turn it on.
# Wi-Fi sign-in check: on or off (your choice is kept)
connectivity-check state="on":
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      on)  v=true;  msg="On: every 5 minutes, NetworkManager asks fedoraproject.org whether the internet works." ;;
      off) v=false; msg="Off: NetworkManager doesn't check. On Wi-Fi with a sign-in page, open any website to sign in." ;;
      *)   echo "Use: ujust connectivity-check on|off"; exit 1 ;;
    esac
    busctl set-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager \
        org.freedesktop.NetworkManager ConnectivityCheckEnabled b "$v"
    echo "$msg"

# Open and save dialogs: Dux Files (DMS's file manager, the default) or GTK's dialog.
# Changes ~/.config/xdg-desktop-portal/hyprland-portals.conf, keeping its other lines.
# File dialogs: dux or gtk (your choice is kept)
file-dialogs state="dux":
    #!/usr/bin/env bash
    set -eu
    f="$HOME/.config/xdg-desktop-portal/hyprland-portals.conf"
    key=org.freedesktop.impl.portal.FileChooser
    case "{{state}}" in
      dux) v="dfiles;gtk"; msg="Open and save dialogs now come from Dux Files." ;;
      gtk) v="gtk";        msg="Open and save dialogs now come from GTK's file dialog." ;;
      *)   echo "Use: ujust file-dialogs dux|gtk"; exit 1 ;;
    esac
    if [ -f "$f" ] && grep -q "^$key=" "$f"; then
        sed -i "s|^$key=.*|$key=$v|" "$f"
    elif [ -f "$f" ] && grep -q '^\[preferred\]' "$f"; then
        sed -i "/^\[preferred\]/a $key=$v" "$f"
    elif [ -f "$f" ]; then
        printf '\n[preferred]\n%s=%s\n' "$key" "$v" >> "$f"
    elif [ "{{state}}" = gtk ]; then
        mkdir -p "${f%/*}"
        printf '[preferred]\ndefault=hyprland;gtk\n%s=%s\n' "$key" "$v" > "$f"
    fi
    # The portal reads its settings when it starts. Restarting it closes open dialogs.
    systemctl --user restart xdg-desktop-portal.service 2>/dev/null || true
    echo "$msg"

# GeoClue's agent, at login. Off on Oni Blue (setup finds your city once, then stops).
# "on" lets apps such as DMS's weather and night mode ask where you are.
# Location for apps: on or off (your choice is kept)
location state="on":
    #!/usr/bin/env bash
    set -eu
    f="$HOME/.config/autostart/geoclue-demo-agent.desktop"
    unit='app-geoclue\x2ddemo\x2dagent@autostart.service'
    case "{{state}}" in
      on)  mkdir -p "${f%/*}"
           grep -v '^Hidden=' /etc/xdg/autostart/geoclue-demo-agent.desktop > "$f"
           systemctl --user daemon-reload
           systemctl --user start "$unit" 2>/dev/null || true
           echo "Location is on: apps can ask GeoClue where you are. DMS Settings -> Weather has Auto location." ;;
      off) systemctl --user stop "$unit" 2>/dev/null || true
           rm -f "$f"
           systemctl --user daemon-reload
           echo "Location is off: GeoClue tells no app where you are."
           echo "(If DMS Settings -> Weather has Auto location on, DMS guesses from your internet address at ip-api.com: turn it off there or type a city.)" ;;
      *)   echo "Use: ujust location on|off"; exit 1 ;;
    esac

# Once a week, rpm-ostree tells Fedora's servers that this PC exists (Fedora version and
# roughly how long it's been installed, no ID). Off on Oni Blue unless you turn it on.
# Fedora's install count (countme): on or off (your choice is kept)
countme state="on":
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      on)  sudo systemctl enable --now rpm-ostree-countme.timer
           echo "On: once a week, Fedora counts this PC (no ID). Thanks for being counted." ;;
      off) sudo systemctl disable --now rpm-ostree-countme.timer
           echo "Off: Fedora doesn't count this PC." ;;
      *)   echo "Use: ujust countme on|off"; exit 1 ;;
    esac

# Oni Blue's firewall: the same protection as Fedora Workstation's, but port 22 (ssh)
# is closed. "open 8080/tcp" or "close 8080/tcp" turns the rule for that port on or off
# (or adds one); rules stay in /etc/oni-blue/firewall-rules.json, so updates keep them. "use-firewalld"
# switches to Fedora's firewalld, once you add it (sudo rpm-ostree install firewalld, then
# restart; it isn't in the image); "use-oni" comes back (and turns it on after "off"). Security → Firewall in the launcher does the same with clicks.
# Firewall: status, open|close PORT/tcp, off, use-firewalld|use-oni (your choice is kept)
firewall action="status" port="":
    #!/usr/bin/env bash
    set -eu
    case "{{action}}" in
      status|open|close|off|use-firewalld|use-oni) exec sudo /usr/libexec/oni-blue/firewall "{{action}}" "{{port}}" ;;
      *) echo "Use: ujust firewall status|open PORT/tcp|close PORT/tcp|off|use-firewalld|use-oni"; exit 1 ;;
    esac

# PIN login, like a phone: after you type your password (at start-up, a login or an
# unlock) a short PIN logs you in and unlocks the screen for 72 hours (or what you
# pick), until a restart or 5 wrong PINs. Then the password again; it always works.
# Only on an encrypted disk. "set" turns it on or changes it (your password, then the
# PIN twice), "window 8" picks the hours, "off" turns it off. An administrator can
# turn off another account's PIN: "ujust pin off NAME". DMS Settings -> Plugins ->
# Login and PIN does the same.
# PIN login: status, set, change, window HOURS, off [NAME]
pin action="status" arg="":
    #!/usr/bin/env bash
    set -eu
    case "{{action}}" in
      status|set|change|window) exec /usr/libexec/oni-blue/oni-pin "{{action}}" {{ if arg != "" { quote(arg) } else { "" } }} ;;
      off) if [ -n "{{arg}}" ] && [ "{{arg}}" != "$USER" ]; then exec sudo /usr/libexec/oni-blue/oni-pin off "{{arg}}"; fi
           exec /usr/libexec/oni-blue/oni-pin off ;;
      *) echo "Use: ujust pin status|set|change|window HOURS|off [NAME]"; exit 1 ;;
    esac

# One password for the main account and the disk. "change" changes yours (the disk's too
# for the main account, through the TPM chip if it has one; other accounts never touch
# the disk); "status" says how the disk is locked; "recovery" makes a new recovery key
# (the old one stops working); "chip" sets the TPM chip up again (a new motherboard, or a
# computer that had none; "chip --recovery" when the disk only opens with the recovery
# key); "chip-reset" forgets the chip's wrong tries; "reset NAME" (an admin) sets another
# account's password. The Security app does the same.
# Password, disk and chip: change, status, recovery, chip [--recovery], chip-reset, reset NAME
password action="change" arg="":
    #!/usr/bin/env bash
    set -eu
    case "{{action}}" in
      change) exec /usr/libexec/oni-blue/oni-pin password ;;
      status) exec /usr/libexec/oni-blue/oni-pin disk ;;
      recovery|chip|chip-reset|reset) exec /usr/libexec/oni-blue/oni-pin "{{action}}" {{ if arg != "" { quote(arg) } else { "" } }} ;;
      *) echo "Use: ujust password change|status|recovery|chip [--recovery]|chip-reset|reset NAME"; exit 1 ;;
    esac

# Saved passwords: whether the keyring is open, and which app hands your SSH keys to ssh
# and git ("ssh keyring", "ssh 1password" or "ssh bitwarden"; new terminals use it). The
# Security app's Saved passwords page does the same, and fixes a keyring that no longer
# opens with your login password. docs/MAINTAINING.md -> Saved passwords
# Saved passwords: status, or ssh keyring|1password|bitwarden
passwords action="status" agent="":
    #!/usr/bin/env bash
    set -eu
    h=/usr/libexec/oni-blue/passwords
    case "{{action}}" in
      status)
        s=$($h status)
        case "$(jq -r .login <<<"$s")" in
          open) echo "Your saved passwords (the keyring) are open." ;;
          locked) echo "Your saved passwords (the keyring) are locked. Security -> Saved passwords opens or fixes them." ;;
          *) echo "No keyring is running. Log out and back in." ;;
        esac
        a=$(jq -r .ssh <<<"$s")
        case "$a:$(jq -r --arg a "$a" '.sshState[$a] // ""' <<<"$s")" in
          keyring:*|*:ok) echo "SSH keys come from: $a" ;;
          1password:sandbox) echo "SSH keys should come from 1Password, but ssh can't reach it: this 1Password is from Flathub, which keeps its agent in its sandbox. ujust install-1password switches to 1Password's own package." ;;
          *:closed) echo "SSH keys should come from $a, but it isn't running. Open it." ;;
          *) echo "SSH keys should come from $a, but its SSH agent is off. Turn it on in its settings." ;;
        esac ;;
      ssh)
        case "{{agent}}" in
          keyring|1password|bitwarden) $h ssh-agent "{{agent}}" >/dev/null && echo "SSH keys come from {{agent}} now. New terminals use it." ;;
          *) echo "Use: ujust passwords ssh keyring|1password|bitwarden"; exit 1 ;;
        esac ;;
      *) echo "Use: ujust passwords [status | ssh keyring|1password|bitwarden]"; exit 1 ;;
    esac

# Homebrew belongs to one account, the first one made (brew-setup.service gives it to UID
# 1000), and brew-update/brew-upgrade.service run as that account. Before you remove that
# account (DMS Settings -> Users & accounts -> Delete user), or when someone else should
# own Homebrew: this hands over its folder and its automatic updates (drop-ins in
# /etc/systemd/system/brew-*.service.d). Without a name it says who owns it now.
# docs/MAINTAINING.md -> Homebrew and root
# Give Homebrew to another account (an admin): homebrew-owner NAME
homebrew-owner name="":
    #!/usr/bin/env bash
    set -u
    name={{ quote(name) }}
    if [ ! -d /home/linuxbrew/.linuxbrew ]; then echo "Homebrew isn't set up on this PC."; exit 1; fi
    now="$(stat -c %U /home/linuxbrew/.linuxbrew)"
    [ "$now" = UNKNOWN ] && now="a removed account (number $(stat -c %u /home/linuxbrew/.linuxbrew))"
    if [ -z "$name" ]; then
        echo "Homebrew belongs to $now."
        echo "To give it to another account: ujust homebrew-owner NAME"; exit 0
    fi
    uid="$(id -u -- "$name" 2>/dev/null)" || { echo "There's no account called $name. Nothing changed."; exit 1; }
    if [ "$uid" -lt 1000 ]; then echo "$name is a system account. Nothing changed."; exit 1; fi
    gid="$(id -g -- "$name")"
    echo "Giving Homebrew to $name (an admin's password)…"
    rc=0
    pkexec sh -c 'chown -R "$2:$3" /home/linuxbrew || exit 1
        for s in brew-update brew-upgrade; do
            mkdir -p "/etc/systemd/system/$s.service.d" || exit 1
            printf "[Service]\nUser=%s\n" "$1" > "/etc/systemd/system/$s.service.d/50-oni-blue-owner.conf" || exit 1
        done
        systemctl daemon-reload' sh "$name" "$uid" "$gid" || rc=$?
    case $rc in
      0) echo "Homebrew belongs to $name now, and updates as $name." ;;
      126|127) echo "Nothing changed (no admin password given)."; exit 1 ;;
      *) echo "That didn't finish (code $rc). Run it again."; exit 1 ;;
    esac

# Blur and see-through windows cost memory (more on big screens and built-in graphics).
# RAM saver turns off DMS's blur, its screen frame and the see-through button, and makes
# windows solid. "off" brings back what it changed; a setting you changed in DMS
# Settings meanwhile stays yours. "status" also says whether it's recommended here.
# RAM saver: on, off or status (your choice is kept)
ram-saver state="status":
    @/usr/libexec/oni-blue/ram-saver {{state}}

# New accounts start with Oni Blue's sleep times (screen off, lock, sleep; on battery and
# plugged in) and battery warnings, in DMS's own settings. An account made before they
# existed keeps its own until it asks: this copies them in, through DMS while it runs.
# Change any of them later in DMS Settings -> Power & sleep and Battery. "status" shows
# what this account has now. docs/MAINTAINING.md -> Sleep and battery.
# Sleep and battery: Oni Blue's idle times for your account (apply or status)
sleep-defaults state="status":
    #!/usr/bin/env bash
    set -euo pipefail
    skel=/etc/skel/.config/dms/settings.json
    keys="acMonitorTimeout acLockTimeout acPostLockMonitorTimeout acSuspendTimeout batteryMonitorTimeout batteryLockTimeout batteryPostLockMonitorTimeout batterySuspendTimeout lockBeforeSuspend batteryNotifyLow batteryAutoPowerSaver acProfileName fadeToLockEnabled"
    case "{{state}}" in apply|status) ;; *) echo "Use: ujust sleep-defaults apply|status" >&2; exit 1 ;; esac
    if ! dms ipc call settings get acLockTimeout >/dev/null 2>&1; then
        echo "DMS isn't running for you: run this in a terminal on your desktop." >&2; exit 1
    fi
    for k in $keys; do
        want="$(jq -r --arg k "$k" '.[$k]' "$skel")"
        have="$(dms ipc call settings get "$k" | tr -d '"')"
        if [ "{{state}}" = apply ] && [ "$have" != "$want" ]; then
            [ "$(dms ipc call settings set "$k" "$want")" = SETTINGS_SET_SUCCESS ] \
                || { echo "$k: DMS didn't take $want" >&2; exit 1; }
            printf '%-30s %s (was %s)\n' "$k" "$want" "$have"
        else
            printf '%-30s %s%s\n' "$k" "$have" "$([ "$have" = "$want" ] || echo "   (Oni Blue: $want)")"
        fi
    done
    [ "{{state}}" = apply ] && echo "Done. DMS Settings -> Power & sleep shows them." || true

# The Oni Blue logo and system info when you open a terminal (fastfetch, in Ghostty).
# On by default. "off" keeps it off for you until you turn it on again. Type
# `fastfetch` any time to see it.
# Terminal logo: on, off or status
fastfetch state="status":
    #!/usr/bin/env bash
    f="$HOME/.config/oni-blue/fastfetch-off"
    case "{{state}}" in
        on)  rm -f "$f"; echo "On: new terminal windows show the logo and system info." ;;
        off) mkdir -p "$(dirname "$f")"; : > "$f"; echo "Off: terminal windows open straight to the prompt. Turn it back on: ujust fastfetch on" ;;
        status) if [ -e "$f" ]; then echo "Off (ujust fastfetch on turns it on)"; else echo "On (ujust fastfetch off turns it off)"; fi ;;
        *) echo "Use: ujust fastfetch on|off|status" >&2; exit 1 ;;
    esac

# Oni Blue offered ArtCraft's own source in Bazaar from 2026-12-02 to 2026-12-14 (owner: its
# apps didn't work well enough). "off" removes the launcher, every app from that source,
# and the source. "on" is gone.
# Remove ArtCraft's apps and source
artcraft state:
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      off) for a in $(flatpak list --system --app --columns=application,origin | awk '$2 == "artcraft-oci" { print $1 }'); do
               flatpak uninstall --system -y "$a" || true
           done
           /usr/libexec/oni-blue/flatpak-unused
           flatpak remote-delete --system --force artcraft-oci 2>/dev/null || true
           echo "ArtCraft's launcher and apps are gone, and nothing asks getartcraft.com any more."
           echo "Apps the launcher put in your home folder itself, if any, stay: remove them in the launcher first." ;;
      *)   echo "Use: ujust artcraft off (Oni Blue no longer offers ArtCraft)"; exit 1 ;;
    esac

# Blender that renders with an AMD or Intel graphics card: blender.org's own build in a
# toolbox container that holds the card's runtime from Fedora (AMD about 4 GB, Intel about
# 600 MB), updated daily. NVIDIA cards render in Blender from Bazaar already. "remove"
# takes it off (your .blend files and Blender's settings stay); "status" says what's there.
# Blender with GPU rendering on AMD and Intel graphics (remove, status)
blender-gpu action="install":
    /usr/libexec/oni-blue/blender-gpu {{action}}

# H.264 and HEVC: most MP4 and MOV videos, and HEIC photos from phones. Patented, so Fedora
# and Oni Blue leave them out (owner, 2026-12-15: opt-in, never shipped). This adds RPM
# Fusion's libavcodec-freeworld on this PC: ffmpeg (Files' thumbnails), GStreamer's libav
# and libheif (HEIC) then decode them. Signed packages (gpgcheck=1, RPM Fusion's key from
# distribution-gpg-keys). docs/MAINTAINING.md -> File previews
# Codecs for most MP4 and MOV videos and HEIC photos (thumbnails, video apps). Add --remove to undo
install-codecs *args:
    #!/usr/bin/bash
    set -euo pipefail
    case "{{args}}" in
      --remove)
        # The repo file goes only once the package is gone, and only if this command wrote it
        pkexec sh -c '/usr/libexec/oni-blue/rpm-ostree-idle && rpm-ostree uninstall libavcodec-freeworld && { grep -q "ujust install-codecs" /etc/yum.repos.d/rpmfusion-free.repo 2>/dev/null && rm -f /etc/yum.repos.d/rpmfusion-free.repo; true; }' \
            || { echo "The codecs weren't removed (not added with this command, or another update is running: try again later)."; exit 1; }
        echo "The codecs are removed after you restart."
        exit 0 ;;
      "") ;;
      *) echo "Use: ujust install-codecs [--remove]"; exit 1 ;;
    esac
    echo "How it installs: libavcodec-freeworld from RPM Fusion's signed repository, added to the system (rpm-ostree)."
    echo "Why: H.264 and HEVC are patented, so Fedora and Oni Blue can't include them. Your PC downloads them itself."
    echo "System updates: each one installs it again, so it takes a little longer. When RPM Fusion can't be reached, or hasn't caught up with Fedora's ffmpeg yet, that night's update stops and tries again the next night."
    echo "Adding the codecs (you'll be asked for your password once)…"
    # Exit 3: added, but it couldn't go live (say an update is waiting): it works after a restart.
    rc=0
    pkexec sh -c 'repo=/etc/yum.repos.d/rpmfusion-free.repo
        if ! rpm -q libavcodec-freeworld >/dev/null 2>&1; then
            new=
            if ! grep -qs "^\[rpmfusion-free\]" /etc/yum.repos.d/*.repo; then
                new=1
                key=file:///usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-free-fedora-\$releasever
                printf "%s\n" "# Added by ujust install-codecs; ujust install-codecs --remove takes it away" \
                    "[rpmfusion-free]" "name=RPM Fusion for Fedora \$releasever - Free" \
                    "metalink=https://mirrors.rpmfusion.org/metalink?repo=free-fedora-\$releasever&arch=\$basearch" \
                    "enabled=1" "gpgcheck=1" "gpgkey=$key" "" \
                    "[rpmfusion-free-updates]" "name=RPM Fusion for Fedora \$releasever - Free - Updates" \
                    "metalink=https://mirrors.rpmfusion.org/metalink?repo=free-fedora-updates-released-\$releasever&arch=\$basearch" \
                    "enabled=1" "gpgcheck=1" "gpgkey=$key" > "$repo"
            fi
            /usr/libexec/oni-blue/rpm-ostree-idle || { [ -z "$new" ] || rm -f "$repo"; exit 1; }
            rpm-ostree install --idempotent --apply-live -y libavcodec-freeworld \
                || rpm-ostree install --idempotent -y libavcodec-freeworld \
                || { [ -z "$new" ] || rm -f "$repo"; exit 1; }
            ffmpeg -hide_banner -decoders 2>/dev/null | grep -q " hevc " || exit 3
        fi' || rc=$?
    case $rc in
      0) ;;
      3) echo "The codecs are added. They work after you restart."; exit 0 ;;
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "The codecs weren't added. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac
    # Files remembers which files had no thumbnail until it restarts
    pgrep -x dfiles >/dev/null && dfiles restart >/dev/null 2>&1 || true
    echo "Done. MP4, MOV and HEIC files now show thumbnails in Files."

# Mouse buttons and gestures. Any mouse: bind its buttons in DMS Keybinds (status shows how).
# Logitech: Solaar from Flathub, in the tray from login, with starter gestures for the thumb
# button (only when you have no Solaar rules). Gaming mice: Piper from Flathub.
# Only one Logitech tool may run: it refuses while logiops, OpenLogi or Mouser runs.
# Mouse buttons and gestures: Solaar for Logitech, Piper for gaming mice (status, remove)
mouse action="status" what="":
    /usr/libexec/oni-blue/mouse {{action}} {{what}}

# Boot a bootc image in a throwaway VM and open a terminal in it (DX; x86 and ARM)
test-image image="localhost/oni-blue-check":
    bcvk ephemeral run-ssh {{image}}

# Tailscale from Tailscale's own signed Fedora repository, plus the Trayscale app. Add --remove to undo
install-tailscale *args:
    #!/usr/bin/bash
    set -euo pipefail
    case "{{args}}" in
      --remove)
        flatpak uninstall -y --noninteractive dev.deedles.Trayscale 2>/dev/null || true
        # The repo file goes only once the package is gone: without it, a layered tailscale stops updates
        pkexec sh -c '/usr/libexec/oni-blue/rpm-ostree-idle && rpm-ostree uninstall tailscale && { systemctl disable --now tailscaled.service 2>/dev/null; rm -f /etc/yum.repos.d/tailscale.repo; }' \
            || { echo "Tailscale wasn't removed (not added with this command, or another update is running: try again later)."; exit 1; }
        echo "Tailscale is removed after you restart. Your login stays in /var/lib/tailscale."
        exit 0 ;;
      "") ;;
      *) echo "Use: ujust install-tailscale [--remove]"; exit 1 ;;
    esac
    # How it installs, and what it does to system updates: every install command says so (MAINTAINING -> ujust install commands)
    echo "How it installs: from Tailscale's signed repository for Fedora, added to the system (rpm-ostree)."
    echo "Why: Tailscale is a system service that changes how this PC connects. An app in your home folder can't do that."
    echo "System updates: each one installs it again, so it takes a little longer. When Tailscale's repository can't be reached, that night's update stops and tries again the next night."
    echo "Adding Tailscale (you'll be asked for your password once)…"
    # Same steps as Tailscale's guide for Fedora Silverblue; packages are GPG-checked (repo_gpgcheck=1, gpgcheck=1).
    # Already there (this command before, or added another way): only the service and operator.
    # Exit 3: added, but it couldn't go live (say an update is waiting): it works after a restart.
    rc=0
    pkexec sh -c 'if ! command -v tailscale >/dev/null; then
            curl -fsSL https://pkgs.tailscale.com/stable/fedora/tailscale.repo -o /etc/yum.repos.d/tailscale.repo || exit 1
            /usr/libexec/oni-blue/rpm-ostree-idle || exit 1
            rpm-ostree install --idempotent --apply-live -y tailscale || rpm-ostree install --idempotent -y tailscale || exit 1
            command -v tailscale >/dev/null || exit 3
        fi
        systemctl enable --now tailscaled.service || exit 1
        for _ in $(seq 30); do tailscale status >/dev/null 2>&1 && break; [ -S /run/tailscale/tailscaled.sock ] && break; sleep 1; done
        tailscale set --operator="$1"' sh "$(id -un)" || rc=$?
    case $rc in
      0) ;;
      3) echo "Tailscale is added. Restart, then run ujust install-tailscale again to start it." ;;
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "Tailscale wasn't added. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac
    flatpak install -y --noninteractive flathub dev.deedles.Trayscale || echo "Trayscale didn't install; get it from Bazaar later."
    [ "$rc" = 3 ] || echo "Done. Open Trayscale, or run: tailscale up"

# 1Password from 1Password's own signed repository (no Fedora version in its path), with
# its CLI (op). Its SSH agent and unlock with your system password need this package: the
# Flathub build isn't 1Password's and has neither. Its browser extension can't reach the app
# from a Flathub browser (1Password's own answer: both must be native), so the extension
# signs in on its own. It locks with the screen (oni-1password-lock.service). Layered, two things
# need help (tested 2026-12-07, 8.12.48): its /opt files go to /usr/lib/opt with a link
# made at boot (made now, so it opens at once), and the people allowed to approve its CLI
# and SSH agent come from /etc/passwd, which the package can't see while layering, so the
# list stays empty. A copy with them goes to /etc/polkit-1/actions (polkit reads it there
# too). Security -> Saved passwords offers this. docs/MAINTAINING.md -> ujust install commands
# 1Password, with its SSH agent and CLI. Add --remove to undo
install-1password *args:
    #!/usr/bin/bash
    set -euo pipefail
    case "{{args}}" in
      --remove)
        # The repo file goes only once the package is gone: without it, a layered 1password stops updates
        pkexec sh -c '/usr/libexec/oni-blue/rpm-ostree-idle && rpm-ostree uninstall 1password 1password-cli && rm -f /etc/yum.repos.d/1password.repo /etc/polkit-1/actions/com.1password.1Password.policy' \
            || { echo "1Password wasn't removed (not added with this command, or another update is running: try again later)."; exit 1; }
        echo "1Password is removed after you restart. Your vaults stay in your 1Password account."
        exit 0 ;;
      "") ;;
      *) echo "Use: ujust install-1password [--remove]"; exit 1 ;;
    esac
    echo "How it installs: from 1Password's signed repository, added to the system (rpm-ostree), with its command line (op)."
    echo "Why: its SSH agent, its command line and unlocking with your system password need this package. The Flathub copy has none of them."
    echo "System updates: each one installs it again, so it takes a little longer. When 1Password's repository can't be reached, that night's update stops and tries again the next night."
    echo "Adding 1Password (you'll be asked for your password once)…"
    # Exit 3: added, but it couldn't go live (say an update is waiting): it works after a restart.
    rc=0
    pkexec sh -c '
        repo=/etc/yum.repos.d/1password.repo
        # Always back: a power cut after --remove (before the restart) keeps 1Password but not its
        # repo, and updates cannot find it then. Running this again mends that.
        # No apostrophes in this block: one ends the quotes early (scripts/check-quotes.py).
        new=""
        if [ ! -e "$repo" ]; then
            new=1
            printf "%s\n" "[1password]" "name=1Password Stable Channel" \
                "baseurl=https://downloads.1password.com/linux/rpm/stable/\$basearch" \
                "enabled=1" "gpgcheck=1" "repo_gpgcheck=1" \
                "gpgkey=https://downloads.1password.com/linux/keys/1password.asc" > "$repo" || exit 1
        fi
        # Asks the next boot, not rpm -q: after --remove, the running system still has it until a restart
        if ! rpm-ostree status --json | jq -e ".deployments[0][\"requested-packages\"] | index(\"1password\")" >/dev/null; then
            /usr/libexec/oni-blue/rpm-ostree-idle || { [ -z "$new" ] || rm -f "$repo"; exit 1; }
            if ! rpm-ostree install --idempotent --apply-live -y 1password 1password-cli; then
                rpm-ostree install --idempotent -y 1password 1password-cli || { [ -z "$new" ] || rm -f "$repo"; exit 1; }
            fi
            rpm -q 1password >/dev/null 2>&1 || exit 3
        fi
        systemd-tmpfiles --create /usr/lib/rpm-ostree/tmpfiles.d/1password.conf 2>/dev/null || true
        # Everyone with an account here (ids 1000 to 59999) may approve its CLI and SSH agent
        users=$(getent passwd | awk -F: "\$3 >= 1000 && \$3 < 60000 { printf \"unix-user:%s \", \$1 }")
        mkdir -p /etc/polkit-1/actions
        sed "s|<annotate key=\"org.freedesktop.policykit.owner\"></annotate>|<annotate key=\"org.freedesktop.policykit.owner\">${users% }</annotate>|" \
            /usr/share/polkit-1/actions/com.1password.1Password.policy > /etc/polkit-1/actions/com.1password.1Password.policy
        # polkit misses both files after --apply-live (a new folder, /usr changed under it) until
        # it restarts; the password prompt comes back by itself (tested 2026-12-07)
        systemctl try-restart polkit.service 2>/dev/null || true
    ' || rc=$?
    # It locks when the screen locks (oni-1password-lock.service): from now, not the next login
    [ "$rc" -ne 0 ] || systemctl --user start oni-1password-lock.service 2>/dev/null || true
    # Flathub's 1Password (Bazaar) keeps its SSH agent inside its sandbox, where ssh and git
    # never see it, and has no CLI link: two copies in the launcher would only confuse
    if [ "$rc" -eq 0 ] && flatpak info com.onepassword.OnePassword >/dev/null 2>&1; then
        echo "1Password from Flathub (Bazaar) is here too. Its SSH agent and command line don't reach other apps."
        a=n
        [ ! -t 0 ] || read -r -p "Remove that copy? Your vaults stay in your 1Password account. [Y/n] " a || a=n
        case "$a" in
          [nN]*) echo "Kept. Remove it in Bazaar when you like." ;;
          *) if flatpak uninstall -y --noninteractive com.onepassword.OnePassword >/dev/null; then
                 echo "Removed. Sign in to this 1Password once: the Flathub copy kept its own sign-in."
             else
                 echo "It wasn't removed. Remove it in Bazaar."
             fi ;;
        esac
    fi
    case $rc in
      0) echo "Done. Open 1Password from the launcher. For its SSH agent: 1Password Settings → Developer → Use the SSH agent, then Security → Saved passwords → SSH keys → 1Password." ;;
      3) echo "1Password is added. Restart, then run ujust install-1password again to finish." ;;
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "1Password wasn't added. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac

# Proton Pass, for you, from Proton's own downloads (ai-tools has the details): the app,
# from the .deb Proton's version file names with its SHA-512, into ~/.local/share/oni-blue/apps
# and updated every day (oni-ai-apps-update.timer); and its command line (pass-cli), with
# Proton's installer, into ~/.local/bin (pass-cli update updates it; it needs a Proton Pass
# Plus plan or higher). Proton makes the app for x86 PCs only: ARM PCs get pass-cli.
# Flathub's me.proton.Pass isn't Proton's, so Bazaar hides it. Security -> Saved passwords
# offers this. docs/MAINTAINING.md -> ujust install commands
# Proton Pass, the app and its command line (pass-cli), for you. Add --remove to undo
install-proton-pass *args:
    #!/usr/bin/bash
    set -euo pipefail
    tool=/usr/libexec/oni-blue/ai-tools
    case "{{args}}" in
      --remove) "$tool" remove pass-cli && echo "Your Proton Pass account and its settings are untouched."; exit ;;
      "") ;;
      *) echo "Use: ujust install-proton-pass [--remove]"; exit 1 ;;
    esac
    echo "How it installs: Proton's own download, checked against Proton's checksum, into your home folder. No admin password, and system updates stay the same. Details: ujust ai info proton-pass"
    if [ "$(uname -m)" = x86_64 ]; then
        "$tool" install proton-pass || { echo "Check the internet connection and try again."; exit 1; }
    else
        "$tool" install pass-cli || { echo "Check the internet connection and try again."; exit 1; }
        echo "Proton makes its app for x86 PCs only. Here, use its browser extension next to pass-cli."
    fi

# Proton Pass's command line on its own (pass-cli), for you. Add --remove to undo
install-proton-pass-cli *args:
    #!/usr/bin/bash
    set -euo pipefail
    case "{{args}}" in
      --remove) /usr/libexec/oni-blue/ai-tools remove pass-cli ;;
      "") echo "How it installs: Proton's installer, which checks its checksum, into your home folder. No admin password, and system updates stay the same. Details: ujust ai info pass-cli"
          /usr/libexec/oni-blue/ai-tools install pass-cli ;;
      *) echo "Use: ujust install-proton-pass-cli [--remove]"; exit 1 ;;
    esac

# Fedora's own Docker build (moby-engine, Compose, Buildx): no third-party repository, so
# it never holds back a Fedora upgrade (Docker's own repo has a Fedora version in its path
# and lags behind new releases). You join the docker group, which can do anything root
# can: someone who isn't an admin gets that too once an admin types the password. Layered
# packages put their groups in /usr/lib/group, and usermod only reads /etc/group, so the
# line is copied first. Containers and images stay in /var/lib/docker after --remove.
# Podman and toolbox keep working. docs/MAINTAINING.md -> ujust install commands
# Docker Engine from Fedora's packages. Add --remove to undo
install-docker *args:
    #!/usr/bin/bash
    set -euo pipefail
    pkgs="moby-engine docker-compose docker-buildx"
    case "{{args}}" in
      --remove)
        pkexec sh -c '/usr/libexec/oni-blue/rpm-ostree-idle || exit 1; systemctl disable --now docker.socket docker.service 2>/dev/null; rpm-ostree uninstall $1' sh "$pkgs" \
            || { echo "Docker wasn't removed (not added with this command, or another update is running: try again later)."; exit 1; }
        echo "Docker is removed after you restart. Its containers and images stay in /var/lib/docker."
        exit 0 ;;
      "") ;;
      *) echo "Use: ujust install-docker [--remove]"; exit 1 ;;
    esac
    echo "How it installs: Fedora's own Docker packages, added to the system (rpm-ostree)."
    echo "Why: Docker's service runs as root for the whole PC. Podman is already here and runs most docker commands without this."
    echo "System updates: each one installs it again, so it takes a little longer. The packages come from Fedora, like the update itself."
    echo "Adding Docker (you'll be asked for an admin's password once)…"
    # Exit 3: added, but it couldn't go live (say an update is waiting): it works after a restart.
    rc=0
    pkexec sh -c 'if ! command -v dockerd >/dev/null; then
            /usr/libexec/oni-blue/rpm-ostree-idle || exit 1
            rpm-ostree install --idempotent --apply-live -y $2 || rpm-ostree install --idempotent -y $2 || exit 1
            command -v dockerd >/dev/null || exit 3
        fi
        systemd-sysusers >/dev/null 2>&1 || true
        grep -q "^docker:" /etc/group || grep "^docker:" /usr/lib/group >> /etc/group || exit 1
        usermod -aG docker "$1" || exit 1
        systemctl enable --now docker.socket' sh "$(id -un)" "$pkgs" || rc=$?
    case $rc in
      0) echo "Done. Log out and back in once (for the docker group), then try: docker run hello-world" ;;
      3) echo "Docker is added. Restart, then run ujust install-docker again to finish." ;;
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "Docker wasn't added. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac

# Visual Studio Code from Microsoft's signed repository. Its path has no Fedora version,
# so it never holds back a Fedora upgrade, and VS Code updates with the system. The
# Flathub app runs in a sandbox that sees little of your tools and toolbox. The repo file
# goes only after the package (without it a layered package stops updates), and when
# the install fails. Settings stay in ~/.config/Code after --remove.
# docs/MAINTAINING.md -> ujust install commands
# VS Code from Microsoft's repository. Add --remove to undo
install-vscode *args:
    #!/usr/bin/bash
    set -euo pipefail
    case "{{args}}" in
      --remove)
        pkexec sh -c '/usr/libexec/oni-blue/rpm-ostree-idle && rpm-ostree uninstall code && rm -f /etc/yum.repos.d/vscode.repo' \
            || { echo "VS Code wasn't removed (not added with this command, or another update is running: try again later)."; exit 1; }
        echo "VS Code is removed after you restart. Your settings stay in ~/.config/Code."
        exit 0 ;;
      "") ;;
      *) echo "Use: ujust install-vscode [--remove]"; exit 1 ;;
    esac
    echo "How it installs: from Microsoft's signed repository, added to the system (rpm-ostree). It updates with the system."
    echo "Why: the Flathub app runs in a sandbox that sees little of your tools and toolboxes."
    echo "System updates: each one installs it again, so it takes a little longer. When Microsoft's repository can't be reached, that night's update stops and tries again the next night."
    echo "Adding VS Code (you'll be asked for an admin's password once)…"
    rc=0
    pkexec sh -c 'if ! command -v code >/dev/null; then
            [ -f /etc/yum.repos.d/vscode.repo ] || printf "%s\n" "[code]" "name=Visual Studio Code" \
                "baseurl=https://packages.microsoft.com/yumrepos/vscode" "enabled=1" "gpgcheck=1" \
                "gpgkey=https://packages.microsoft.com/keys/microsoft.asc" > /etc/yum.repos.d/vscode.repo || exit 1
            /usr/libexec/oni-blue/rpm-ostree-idle || { rpm-ostree status --json | grep "\"code\"" >/dev/null || rm -f /etc/yum.repos.d/vscode.repo; exit 1; }
            rpm-ostree install --idempotent --apply-live -y code || rpm-ostree install --idempotent -y code \
                || { rpm-ostree status --json | grep "\"code\"" >/dev/null || rm -f /etc/yum.repos.d/vscode.repo; exit 1; }
            command -v code >/dev/null || exit 3
        fi' || rc=$?
    case $rc in
      0) echo "Done. VS Code is in your apps." ;;
      3) echo "VS Code is added. It's in your apps after you restart." ;;
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "VS Code wasn't added. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac

# Updates come from one channel. stable: a build that also passed a test boot. testing:
# every build that passes the build's checks, often a day ahead. Switching keeps the
# signature check (the same signed images), your files and your settings, and applies at
# the next restart. Back to stable can mean an older version until stable catches up;
# what's new stays quiet then. Only for a PC that follows ONI BLUE's :stable or :testing.
# docs/MAINTAINING.md -> Who can update
# Update channel: stable or testing (switching needs an admin)
channel which="":
    #!/usr/bin/env bash
    set -u
    st="$(rpm-ostree status --json 2>/dev/null)" || { echo "rpm-ostree didn't answer. Try again in a minute."; exit 1; }
    now="$(jq -r '.deployments[] | select(.booted) | ."container-image-reference" // empty' <<<"$st")"
    next="$(jq -r '.deployments[0]."container-image-reference" // empty' <<<"$st")"
    tag() { case "$1" in *ghcr.io/onitsoga-labs/oni-blue*:stable) echo stable ;; *ghcr.io/onitsoga-labs/oni-blue*:testing) echo testing ;; *) echo "${1:-unknown}" ;; esac; }
    case "{{which}}" in
      "") echo "Channel: $(tag "$now")"
          [ "$next" != "$now" ] && echo "After the next restart: $(tag "$next")"
          echo "Switch: ujust channel stable, or ujust channel testing"; exit 0 ;;
      stable|testing) ;;
      *) echo "Use: ujust channel [stable|testing]"; exit 1 ;;
    esac
    case "$(tag "$next")" in
      {{which}}) echo "Already on {{which}}$([ "$next" != "$now" ] && echo " after the next restart")."; exit 0 ;;
      stable|testing) ;;
      *) echo "This PC follows $next, not an ONI BLUE channel. Nothing changed."; exit 1 ;;
    esac
    echo "Switching to {{which}} (you'll be asked for an admin's password)…"
    rc=0
    /usr/libexec/oni-blue/rpm-ostree-idle || exit 1
    pkexec rpm-ostree rebase "${next%:*}:{{which}}" || rc=$?
    case $rc in
      0) echo "Done. Restart to switch to {{which}}." ;;
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "The switch didn't finish. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac

# The graphics driver comes with the image. Each edition has three: standard (AMD and
# Intel, or NVIDIA on the open-source nouveau driver), nvidia (NVIDIA's driver: GTX 16,
# RTX 20 and newer) and nvidia-legacy (NVIDIA's 580 driver: GTX 900, GTX 10, Titan V).
# With no name it shows your cards and the image that fits, and offers to switch.
# Switching keeps your files, apps, settings and channel, and applies at the next
# restart. With Secure Boot on, NVIDIA's driver needs its key set up once, on a blue
# screen at that restart; "secureboot" brings the screen back if you missed it.
# docs/MAINTAINING.md -> Graphics (NVIDIA images)
# Graphics: which image fits, or switch to standard, nvidia or nvidia-legacy (needs an admin)
graphics which="":
    #!/usr/bin/env bash
    set -u
    G=/usr/libexec/oni-blue/graphics
    # The blue screen (shim's MokManager) at the restart: what to press
    steps() {
        echo
        echo "After the restart, a blue screen asks about a key. Use the arrow keys and Enter:"
        echo "  1. Choose Enroll MOK, then Continue, then Yes."
        echo "  2. Type the password universalblue and press Enter. Nothing shows as you type,"
        echo "     and the screen uses a US keyboard layout."
        echo "  3. Choose Reboot."
        echo "Missed it? Run ujust graphics secureboot, then restart again."
        echo
    }
    restart() {
        read -rp "Restart now? [y/N] " a
        if [[ "$a" =~ ^[Yy] ]]; then systemctl reboot; fi
    }
    t="{{which}}"
    case "$t" in
      secureboot)
        info="$("$G" --json)"
        if [ "$(jq -r .secure_boot <<<"$info")" != true ]; then
            echo "Secure Boot is off, so NVIDIA's driver needs no key. Nothing changed."; exit 0
        fi
        if [ "$(jq -r .key_enrolled <<<"$info")" = true ]; then
            echo "NVIDIA's key is already set up. Nothing changed."; exit 0
        fi
        steps
        echo "Setting up NVIDIA's key (you'll be asked for an admin's password)…"
        rc=0
        pkexec "$G" enroll || rc=$?
        case $rc in
          0) restart ;;
          3) ;;   # already set up: it said so
          126|127) echo "Nothing changed (no password given)."; exit 1 ;;
          *) echo "The key wasn't set up. Run it again."; exit 1 ;;
        esac
        exit 0 ;;
      "")
        "$G"
        t="$("$G" recommend)"
        # Nothing to offer when this image fits (exit 3), or when it can't switch here
        plan="$("$G" switch "$t" --dry-run)" || exit 0
        echo
        read -rp "Switch to $t now? [y/N] " a
        [[ "$a" =~ ^[Yy] ]] || { echo "Nothing changed."; exit 0; } ;;
      standard|nvidia|nvidia-legacy)
        rc=0
        plan="$("$G" switch "$t" --dry-run)" || rc=$?
        case $rc in 0) ;; 3) echo "$plan"; exit 0 ;; *) exit 1 ;; esac
        rec="$("$G" recommend)"
        if [ "$t" != "$rec" ]; then
            echo "This PC's graphics fit $rec better (ujust graphics shows why)."
            read -rp "Switch to $t anyway? [y/N] " a
            [[ "$a" =~ ^[Yy] ]] || { echo "Nothing changed."; exit 0; }
        fi ;;
      *) echo "Use: ujust graphics [standard|nvidia|nvidia-legacy|secureboot]"; exit 1 ;;
    esac
    # Secure Boot is on and NVIDIA's key isn't set up: the switch queues it
    key=; if grep -q -- '--import' <<<"$plan"; then key=1; steps; fi
    echo "Switching to $t (you'll be asked for an admin's password)…"
    rc=0
    pkexec "$G" switch "$t" || rc=$?
    case $rc in
      0) if [ -n "$key" ]; then steps; fi; restart ;;
      3) ;;   # already on it: it said so
      126|127) echo "Nothing changed (no password given)."; exit 1 ;;
      *) echo "The switch didn't finish. Check the internet connection, or wait for a running update, then try again."; exit 1 ;;
    esac

# The SSH server, off by default with port 22 closed (owner, 2026-12-01). "on" starts it
# and turns the firewall's SSH rule on (ujust firewall); "off" stops it and
# closes the port. While it's on, anyone on your network can try your accounts'
# passwords: use strong ones, or keys (~/.ssh/authorized_keys plus "PasswordAuthentication
# no" in /etc/ssh/sshd_config.d/). docs/MAINTAINING.md -> ujust install commands
# Remote login (SSH): on, off or status (on and off need an admin)
ssh state="status":
    #!/usr/bin/env bash
    set -u
    where="ssh $(id -un)@$(uname -n).local"
    case "{{state}}" in
      status)
        if systemctl -q is-active sshd.service; then echo "On. From another computer: $where"
        else echo "Off. Turn it on: ujust ssh on"; fi ;;
      on)
        echo "While it's on, anyone on your network can try to sign in with this PC's passwords."
        rc=0
        pkexec sh -c 'systemctl enable --now sshd.service || exit 1; /usr/libexec/oni-blue/firewall open 22/tcp >/dev/null || exit 2' || rc=$?
        case $rc in
          0) echo "On. From another computer: $where"; echo "Turn it off: ujust ssh off" ;;
          2) echo "The SSH server is on, but port 22 isn't open in the firewall (see above)." ;;
          126|127) echo "Nothing changed (no password given)."; exit 1 ;;
          *) echo "The SSH server didn't start. See: journalctl -u sshd"; exit 1 ;;
        esac ;;
      off)
        rc=0
        pkexec sh -c 'systemctl disable --now sshd.service || exit 1; /usr/libexec/oni-blue/firewall close 22/tcp >/dev/null || exit 2' || rc=$?
        case $rc in
          0) echo "Off, and port 22 is closed." ;;
          2) echo "The SSH server is off, so nothing answers on port 22, but the firewall keeps it open (see above)." ;;
          126|127) echo "Nothing changed (no password given)."; exit 1 ;;
          *) echo "The SSH server didn't stop. See: journalctl -u sshd"; exit 1 ;;
        esac ;;
      *) echo "Use: ujust ssh on|off|status"; exit 1 ;;
    esac

# From Anthropic's signed repository, with Claude Code (AI Tools does both).
# Claude Desktop: updated daily, no restart. Add --remove to undo
install-claude-desktop *args:
    #!/bin/bash
    set -eu
    if [ "{{args}}" = "--remove" ]; then
        /usr/libexec/oni-blue/ai-tools remove claude-desktop
        echo "Your chats stay in your Claude account."
        exit 0
    fi
    echo "How it installs: Anthropic's signed package, unpacked into your home folder. No admin password, and system updates stay the same. Details: ujust ai info claude-desktop"
    /usr/libexec/oni-blue/ai-tools install claude-desktop
    echo "It updates every day."

# Ollama runs AI models on this PC: installed into your home folder, it serves them on
# this PC only (127.0.0.1:11434) and updates daily. Cloud models and web search start off.
# Ollama: run AI models on this PC. Add --remove to undo (your models stay)
install-ollama *args:
    #!/bin/bash
    set -eu
    if [ "{{args}}" = "--remove" ]; then exec /usr/libexec/oni-blue/ollama-update --remove; fi
    echo "How it installs: Ollama's own release from GitHub, checked against its checksum, into your home folder. No admin password, and system updates stay the same. Details: ujust ai info ollama"
    /usr/libexec/oni-blue/ollama-update --install
    echo "Try it: ollama run gemma3"
    echo "Cloud models and web search are off. To turn them on, set disable_ollama_cloud to false in ~/.ollama/server.json."

# AI tools: AI agents with their desktop apps, Ollama and LM Studio (ujust ai list,
# ujust ai install codex chatgpt, ujust ai update codex, ujust ai remove codex). Same as
# the AI Tools app.
# AI tools: pick AI agents, their desktop apps, Ollama or LM Studio to install
ai *args:
    /usr/libexec/oni-blue/ai-tools {{args}}

# Dictation (Voxtype): press Alt+Space, talk, press Alt+Space again, and the words are
# typed where the cursor is. Speech becomes text on this PC. "on" downloads the speech
# model (75 MB for English, 142 MB for other languages) and starts it at login; "off"
# stops it; "settings" opens Voxtype's settings (model, live typing); with nothing, it
# says how it is.
# Dictation: talk to type with Alt+Space (on, off, status or settings)
dictation action="status":
    /usr/libexec/oni-blue/dictation {{action}}

# Time zone: shows it, or sets it (ujust timezone Europe/Berlin). "list" shows every
# zone. The clock itself stays in sync over the network (timedatectl set-ntp).
# Time zone: show, list or set one
timezone zone="":
    #!/bin/bash
    set -eu
    case "{{zone}}" in
      "") timedatectl status | grep -E 'Local time|Time zone|synchronized'
          echo; echo "Change it: ujust timezone Area/City (ujust timezone list shows them all)" ;;
      list) timedatectl list-timezones ;;
      *) timedatectl set-timezone "{{zone}}" && echo "Time zone: {{zone}}" ;;
    esac

# System language and formats (dates, numbers): shows them, or sets one
# (ujust locale de_DE.UTF-8; "list" shows every one). Applies at the next login.
# DMS Settings -> Language changes DMS alone.
# System language: show, list or set one
locale lang="":
    #!/bin/bash
    set -eu
    case "{{lang}}" in
      "") localectl status
          echo; echo "Change it: ujust locale de_DE.UTF-8 (ujust locale list shows them all)" ;;
      list) localectl list-locales ;;
      *) localectl set-locale "LANG={{lang}}" && echo "System language: {{lang}}. It applies at your next login." ;;
    esac

# Firmware (the PC's own software, from LVFS through fwupd): looks for updates and
# installs them, then shows the PC's firmware security (HSI). Asks before installing.
# Firmware: check for and install updates, show security
firmware:
    #!/bin/bash
    set -u
    fwupdmgr refresh >/dev/null 2>&1 || true
    fwupdmgr get-updates || echo "No firmware updates found."
    if fwupdmgr get-updates >/dev/null 2>&1; then
        read -rp "Install them now? Some need a restart. [y/N] " a
        [[ "$a" =~ ^[Yy] ]] && fwupdmgr update
    fi
    echo; fwupdmgr security 2>/dev/null | head -40 || true

# Start the desktop over with a new account's Hyprland and DMS settings, when yours
# stopped working. Yours move to ~/oni-blue-desktop-backup-<date> first, so nothing is
# lost. Files, apps and passwords stay. Best run from the login screen's safe mode.
# Desktop settings back to a new account's (yours are backed up first)
reset-desktop:
    #!/bin/bash
    set -eu
    b="$HOME/oni-blue-desktop-backup-$(date +%Y%m%d-%H%M%S)"
    echo "This moves your Hyprland and DMS settings to $b"
    echo "and puts a new account's settings in their place. Files, apps and passwords stay."
    read -rp "Go ahead? [y/N] " a
    [[ "$a" =~ ^[Yy] ]] || { echo "Nothing changed."; exit 0; }
    for p in .config/hypr .config/dms .local/state/dms .cache/dms; do
        if [ -e "$HOME/$p" ]; then mkdir -p "$b/${p%/*}"; mv "$HOME/$p" "$b/$p"; fi
        if [ -e "/etc/skel/$p" ]; then mkdir -p "$HOME/${p%/*}"; cp -r "/etc/skel/$p" "$HOME/$p"; fi
    done
    echo "Done. Your old settings are in $b."
    echo "Log out, then pick ONI BLUE at the login screen to use the new ones."

# Free up disk space: old trash, unused app runtimes and container images, old system versions
clean-system:
    #!/bin/bash
    set -u
    echo "Before: $(df -h --output=avail "$HOME" | tail -1 | tr -d ' ') free"
    /usr/libexec/oni-blue/housekeeping
    echo "Apps: removing runtimes no app needs…"
    /usr/libexec/oni-blue/flatpak-unused
    echo "System: removing cached update downloads and old versions beyond the last two…"
    rpm-ostree cleanup --base --repomd >/dev/null 2>&1 || true
    echo "After:  $(df -h --output=avail "$HOME" | tail -1 | tr -d ' ') free"
    echo
    echo "To see what else is big, open QDirStat: qdirstat ~"
    read -rsn1 -p "Press any key to close." || true; echo

# Check that the system is healthy: updates, disks, space, failed services
check-health:
    #!/bin/bash
    set -u
    ok()   { printf '  \e[32m✔\e[0m %s\n' "$*"; }
    warn() { printf '  \e[33m!\e[0m %s\n' "$*"; }
    bad()  { printf '  \e[31m✘\e[0m %s\n' "$*"; }
    echo "System version"
    rpm-ostree status --booted 2>/dev/null | sed -n 's/^● /  /p; s/^ *Version: /  Version: /p' | head -3
    if rpm-ostree status 2>/dev/null | grep -q 'staged'; then ok "A new version is ready. It switches over when you restart"; fi
    if systemctl is-active --quiet greenboot-healthcheck.service; then ok "This version passed its health checks at boot"
    else warn "The boot health check hasn't passed (yet)"; fi
    echo
    echo "Disk space"
    read -r total used avail < <(df -B1 --output=size,used,avail "$HOME" | tail -1)
    pct=$(( used * 100 / total ))
    msg="${pct}% full, $(( avail / 1024 / 1024 / 1024 )) GB free"
    if [ "$pct" -ge 95 ]; then bad "$msg. Run: ujust clean-system"
    elif [ "$pct" -ge 85 ]; then warn "$msg. Run: ujust clean-system"
    else ok "$msg"; fi
    if [ -e /var/lib/oni-blue/reserve ]; then ok "Emergency reserve is in place"
    elif [ -f /var/lib/oni-blue/reserve-state ] && grep -q released /var/lib/oni-blue/reserve-state; then
        warn "Emergency reserve was used. It comes back once there's room"
    else warn "Emergency reserve not set up yet"; fi
    echo
    echo "Disk health"
    if [ -f /var/lib/oni-blue/smart-warning ]; then
        bad "$(sed -n 's/^device=//p' /var/lib/oni-blue/smart-warning): $(sed -n 's/^message=//p' /var/lib/oni-blue/smart-warning)"
        bad "Back up your files soon"
    elif systemctl is-active --quiet smartd.service; then ok "No disk has reported a problem"
    else warn "Disk health monitoring isn't running (normal in a virtual machine)"; fi
    if systemctl show -p Result --value btrfs-scrub.service 2>/dev/null | grep -qx success; then
        ok "Last filesystem checkup: $(systemctl show -p ExecMainExitTimestamp --value btrfs-scrub.service | cut -d' ' -f2-3)"
    else ok "Filesystem checkup runs monthly"; fi
    echo
    echo "Memory"
    if swapon --show=NAME --noheadings | grep -q zram; then ok "Compressed RAM swap (zram) is on"; else warn "zram is off"; fi
    if systemctl is-active --quiet systemd-oomd.service; then ok "Memory guard (systemd-oomd) is on"; else warn "Memory guard is off"; fi
    echo
    # Files another account or root owns (sudo ONI_BREW_GUARD=0 brew ...) make Homebrew's
    # updates fail; homebrew-owner gives them all back
    if [ -d /home/linuxbrew/.linuxbrew ]; then
        echo "Homebrew"
        owner="$(stat -c %U /home/linuxbrew/.linuxbrew)"
        if [ "$owner" = UNKNOWN ]; then bad "Homebrew belongs to a removed account, so it can't update. Run: ujust homebrew-owner NAME"
        elif f="$(find /home/linuxbrew/.linuxbrew -xdev ! -user "$owner" -print -quit 2>/dev/null)" && [ -n "$f" ]; then
            bad "Some Homebrew files aren't $owner's ($f), so its updates fail. Run: ujust homebrew-owner $owner"
        else ok "Homebrew belongs to $owner"; fi
        echo
    fi
    echo "Services"
    sys=$(systemctl --failed --plain --no-legend | awk '{print $1}')
    usr=$(systemctl --user --failed --plain --no-legend | awk '{print $1}')
    if [ -z "$sys$usr" ]; then ok "Nothing has failed"
    else for u in $sys; do bad "$u failed. See: journalctl -b -u $u"; done
         for u in $usr; do bad "$u failed. See: journalctl --user -b -u $u"; done; fi
    echo
