# Oni Blue helpers. Run `ujust <name>`, for example `ujust check-health`.
set shell := ["bash", "-cu"]

# Show every command
default:
    @/usr/bin/just --justfile {{justfile()}} --list --list-heading $'Oni Blue commands (run: ujust <name>):\n'

# Update everything now: the system (applies on restart), apps and Homebrew tools
update:
    #!/bin/bash
    set -u
    echo "System…";   rpm-ostree upgrade || true
    echo "Apps…";     flatpak update -y --noninteractive || true
    if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then echo "Homebrew…"; /home/linuxbrew/.linuxbrew/bin/brew upgrade || true; fi
    if rpm-ostree status | grep -q staged; then echo; echo "A new system version is ready. It switches over when you restart."; fi

# Install (or repair) Helium, Oni Blue's own pick of browser
install-helium:
    /usr/libexec/oni-blue/helium-setup

# Remove Helium (it isn't in Bazaar). Your profiles stay; install-helium brings it back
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
    echo "Want it back? ujust install-helium"

# Install Thorium, or update it now (it checks for updates every day by itself)
install-thorium:
    /usr/libexec/oni-blue/thorium-setup

# Remove Thorium (it isn't in Bazaar). Your profiles stay; install-thorium brings it back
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
    echo "Want it back? ujust install-thorium"

# Links: ask which browser and profile (on), or always open Helium (off)
browser-picker state="on":
    #!/usr/bin/env bash
    case "{{state}}" in
      on)  app=oni-browser-picker.desktop; msg="Links now ask which browser and profile (only when there's a choice)." ;;
      off) app=helium.desktop; msg="Links now open straight in Helium." ;;
      *)   echo "Use: ujust browser-picker on|off"; exit 1 ;;
    esac
    xdg-settings set default-web-browser "$app"
    xdg-mime default "$app" x-scheme-handler/http x-scheme-handler/https text/html
    echo "$msg"

# Plugins from the DMS plugin browser. Off at first: only Oni Blue's own plugins load
# (they live in /etc/xdg/quickshell/dms-plugins and update with the system).
# "on" lets you browse and add any plugin; "off" goes back. Your choice is kept.
dms-plugins state="on":
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      on)  v=false; msg="The DMS plugin browser is on. Plugins you add go in ~/.config/dms/plugins." ;;
      off) v=true;  msg="Only Oni Blue's own plugins load now." ;;
      *)   echo "Use: ujust dms-plugins on|off"; exit 1 ;;
    esac
    # /etc/dms/cli-policy.json wins over our default in /usr/share/dms/cli-policy.json
    printf '{\n  "policy_version": 1,\n  "disable_user_plugins": %s,\n  "disable_registries": %s\n}\n' "$v" "$v" \
      | sudo sh -c 'mkdir -p /etc/dms && cat > /etc/dms/cli-policy.json'
    systemctl --user restart dms.service 2>/dev/null || true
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
    if flatpak remotes --system --columns=name 2>/dev/null | grep -qx artcraft-oci; then
        echo "  on   ArtCraft apps (getartcraft.com)  ujust artcraft on|off"
    else
        echo "  off  ArtCraft apps                    ujust artcraft on|off"
    fi
    case "$(oni-android status 2>/dev/null)" in
        nogoogle) echo "  on   Android: Aurora Store, F-Droid     ujust setup-android" ;;
        google)   echo "  on   Android: Google Play (Google)      ujust setup-android" ;;
        *)        echo "  off  Android apps                    ujust setup-android" ;;
    esac
    echo
    echo "Weather: DMS Settings -> Weather. Its Auto location asks ip-api.com, by your internet address."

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

# GeoClue's agent, at login. Off unless you chose "Use my location" in the installer.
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

# ArtCraft's launcher: pick office, photo, video, design and 3D apps in it (WordCraft,
# PhotoCraft, FilmCraft, CADCraft and more). From ArtCraft's own signed source
# (getartcraft.com, not Flathub), which sees your internet address when it checks for
# updates. "off" removes the launcher, every app from that source, and the source.
# ArtCraft apps: add or remove the launcher (your choice is kept)
artcraft state="on":
    #!/usr/bin/env bash
    set -eu
    case "{{state}}" in
      on)  flatpak remote-add --system --if-not-exists artcraft-oci https://getartcraft.com/artcraft-oci.flatpakrepo
           flatpak install --system -y artcraft-oci ai.storyteller.artcraft-launcher
           echo "The ArtCraft launcher is in your apps. Open it to pick the apps you want." ;;
      off) for a in $(flatpak list --system --app --columns=application,origin | awk '$2 == "artcraft-oci" { print $1 }'); do
               flatpak uninstall --system -y "$a" || true
           done
           flatpak uninstall --system -y --unused >/dev/null 2>&1 || true
           flatpak remote-delete --system --force artcraft-oci 2>/dev/null || true
           echo "ArtCraft's launcher and apps are gone, and nothing asks getartcraft.com any more."
           echo "Apps the launcher put in your home folder itself, if any, stay: remove them in the launcher first." ;;
      *)   echo "Use: ujust artcraft on|off"; exit 1 ;;
    esac

# Boot a bootc image in a throwaway VM and open a terminal in it (DX; x86 and ARM)
test-image image="localhost/oni-blue-check":
    bcvk ephemeral run-ssh {{image}}

# Tailscale add-on: the official Tailscale service plus the Trayscale app. Add --remove to undo
install-tailscale *args:
    /usr/libexec/oni-blue/tailscale-addon {{args}}

# Claude Desktop from Anthropic's signed repository, updated daily (no restart). Add --remove to undo
install-claude-desktop *args:
    #!/bin/bash
    set -eu
    if [ "{{args}}" = "--remove" ]; then
        rm -rf ~/.local/share/claude-desktop ~/.local/bin/claude-desktop ~/.local/share/applications/claude-desktop*.desktop
        echo "Claude Desktop is removed. Your chats stay in your Claude account."
        exit 0
    fi
    /usr/libexec/oni-blue/claude-desktop-update
    echo "Open Claude from the launcher. It updates itself every day."

# Android apps (Waydroid): without Google (Aurora Store, F-Droid), Google Play, or remove
setup-android choice="":
    #!/usr/bin/env bash
    set -u
    now="$(oni-android status)"
    pick="{{choice}}"
    if [ -z "$pick" ]; then
        case "$now" in nogoogle) shown="Android without Google" ;; google) shown="Google Play" ;; *) shown="Not set up" ;; esac
        pick="$(zenity --list --radiolist --title="Android apps" --width=660 --height=360 \
            --text="Android apps run in their own windows. Android is about 1 GB and uses no memory until you open an app.\nNow: $shown" \
            --column="" --column=id --column="Choice" --hide-column=2 --print-column=2 \
            FALSE nogoogle "Without Google: Aurora Store (Play Store apps, no Google account) and F-Droid" \
            FALSE google "Google Play: the real Play Store, signed in with your Google account" \
            FALSE remove "Remove Android and everything in it" 2>/dev/null)" || exit 0
    fi
    case "$pick" in
      nogoogle|google)
        if [ -t 1 ] && [ -n "{{choice}}" ]; then oni-android setup "$pick"
        else oni-android setup "$pick" | zenity --progress --pulsate --auto-close --no-cancel --title="Android apps" --width=480 --text="Starting..." 2>/dev/null; fi ;;
      remove)
        [ "$now" = none ] && { echo "Android isn't set up."; exit 0; }
        if [ -n "{{choice}}" ] || zenity --question --title="Android apps" --width=480 \
            --text="Remove Android and all its apps and data?" --ok-label="Remove" 2>/dev/null; then
            oni-android remove && echo "Android is removed. Want it back? ujust setup-android"
        fi ;;
      *) echo "Use: ujust setup-android [nogoogle|google|remove]"; exit 1 ;;
    esac

# Free up disk space: old trash, unused app runtimes and container images, old system versions
clean-system:
    #!/bin/bash
    set -u
    echo "Before: $(df -h --output=avail "$HOME" | tail -1 | tr -d ' ') free"
    /usr/libexec/oni-blue/housekeeping
    echo "System apps: removing runtimes no app needs…"
    flatpak uninstall --system --unused --noninteractive -y >/dev/null 2>&1 || true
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
    echo "Services"
    sys=$(systemctl --failed --plain --no-legend | awk '{print $1}')
    usr=$(systemctl --user --failed --plain --no-legend | awk '{print $1}')
    if [ -z "$sys$usr" ]; then ok "Nothing has failed"
    else for u in $sys $usr; do bad "$u failed. See: journalctl -b -u $u"; done; fi
    echo
