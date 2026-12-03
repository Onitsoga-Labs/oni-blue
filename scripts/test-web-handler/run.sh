#!/bin/bash
# Offline test of /usr/libexec/oni-blue/web-handler (card ONI-155): mailto: and geo:
# links become the right Gmail, Outlook and OpenStreetMap addresses, and bad links
# fall back to the site's home page.   scripts/test-web-handler/run.sh
set -u
R=$(cd "$(dirname "$0")/../.." && pwd)
W=$R/system_files/usr/libexec/oni-blue/web-handler
pass=0; fail=0
ck() { local got; got=$(python3 -I "$W" --print "$2" "${3:-}" 2>&1)
       if [ "$got" = "$4" ]; then echo "PASS  $1"; pass=$((pass + 1)); else echo "FAIL  $1: $got"; fail=$((fail + 1)); fi; }

ck "gmail compose" gmail 'mailto:a@b.org?subject=Hi there' 'https://mail.google.com/mail/?extsrc=mailto&url=mailto%3Aa%40b.org%3Fsubject%3DHi%20there'
ck "outlook compose" outlook 'mailto:a@b.org' 'https://outlook.live.com/mail/0/deeplink/compose?mailtouri=mailto%3Aa%40b.org'
ck "MAILTO in capitals" gmail 'MAILTO:a@b.org' 'https://mail.google.com/mail/?extsrc=mailto&url=MAILTO%3Aa%40b.org'
ck "gmail with no link" gmail '' 'https://mail.google.com/'
ck "not a mailto link" outlook 'https://evil.example/' 'https://outlook.live.com/mail/'
ck "& cannot add a parameter" gmail 'mailto:a@b.org&x=1' 'https://mail.google.com/mail/?extsrc=mailto&url=mailto%3Aa%40b.org%26x%3D1'
ck "geo point" osm 'geo:48.2082,16.3738' 'https://www.openstreetmap.org/?mlat=48.2082&mlon=16.3738#map=15/48.2082/16.3738'
ck "geo with altitude, crs and zoom" osm 'geo:-33.86,151.21,30;crs=wgs84?z=12' 'https://www.openstreetmap.org/?mlat=-33.86&mlon=151.21#map=12/-33.86/151.21'
ck "geo search" osm 'geo:0,0?q=1600 Amphitheatre Pkwy' 'https://www.openstreetmap.org/search?query=1600%20Amphitheatre%20Pkwy'
ck "geo out of range" osm 'geo:91,0' 'https://www.openstreetmap.org/'
ck "geo not numbers" osm 'geo:nan,inf' 'https://www.openstreetmap.org/'
ck "geo zoom clamped" osm 'geo:1,2?z=99' 'https://www.openstreetmap.org/?mlat=1&mlon=2#map=19/1/2'
ck "osm with no link" osm '' 'https://www.openstreetmap.org/'
ck "unknown service" yahoo '' 'unknown service: yahoo'

# Each menu entry runs the handler with its own service and claims only its own link type
D=$R/system_files/usr/share/applications
for f in gmail:oni-webmail-gmail:mailto outlook:oni-webmail-outlook:mailto osm:oni-webmaps-osm:geo; do
    IFS=: read -r svc id scheme <<< "$f"
    if grep -qx "Exec=/usr/libexec/oni-blue/web-handler $svc %u" "$D/$id.desktop" \
       && grep -qx "MimeType=x-scheme-handler/$scheme;" "$D/$id.desktop" \
       && grep -qx 'NoDisplay=true' "$D/$id.desktop"; then   # not in the launcher (owner, 2026-12-03)
        echo "PASS  $id.desktop"; pass=$((pass + 1))
    else echo "FAIL  $id.desktop"; fail=$((fail + 1)); fi
done
# --ask (the system default until the person picks a site): pick, Cancel, bad answers
S=$(mktemp -d); trap 'rm -rf "$S"' EXIT
askrun() { rm -f "$S/log".*; mkdir -p "$S/home"; HOME=$S/home XDG_CONFIG_HOME= XDG_STATE_HOME= FAKE_PICK=$2 FAKE_LOG=$S/log PATH=$R/scripts/test-web-handler/bin:/usr/bin:/bin \
           python3 -I "$W" --ask "$1"; }
ok() { if eval "$2"; then echo "PASS  $1"; pass=$((pass + 1)); else echo "FAIL  $1"; fail=$((fail + 1)); fi; }
askrun 'mailto:a@b.org' outlook
ok "ask: picked Outlook opens Outlook" '[ "$(cat $S/log.open)" = "https://outlook.live.com/mail/0/deeplink/compose?mailtouri=mailto%3Aa%40b.org" ]'
ok "ask: mail list offers Gmail and Outlook only" 'grep -qx Gmail $S/log.zenity && grep -qx Outlook $S/log.zenity && ! grep -qx OpenStreetMap $S/log.zenity'
ok "ask: says what goes to the site" 'grep -q "subject and text of this mail link" $S/log.zenity'
askrun 'mailto:a@b.org' ''
ok "ask: Cancel opens nothing" '[ ! -e $S/log.open ]'
askrun 'geo:1,2' osm
ok "ask: map list offers OpenStreetMap" 'grep -qx OpenStreetMap $S/log.zenity && ! grep -qx Gmail $S/log.zenity'
ok "ask: picked OpenStreetMap opens it" '[ "$(cat $S/log.open)" = "https://www.openstreetmap.org/?mlat=1&mlon=2#map=15/1/2" ]'
askrun 'geo:1,2' gmail
ok "ask: an answer not on the list opens nothing" '[ ! -e $S/log.open ]'
askrun 'https://x.example/' gmail
ok "ask: not a mail or map link asks nothing" '[ ! -e $S/log.zenity ] && [ ! -e $S/log.open ]'
ok "ask: nothing stored" '[ -z "$(ls -A "$S/home")" ]'

# System default under Hyprland: the ask entry, hidden from the launcher
M=$D/hyprland-mimeapps.list
ok "mimeapps: mailto and geo ask" 'grep -qx "x-scheme-handler/mailto=oni-web-ask.desktop" $M && grep -qx "x-scheme-handler/geo=oni-web-ask.desktop" $M'
ok "oni-web-ask.desktop is hidden and runs --ask" 'grep -qx NoDisplay=true $D/oni-web-ask.desktop && grep -qx "Exec=/usr/libexec/oni-blue/web-handler --ask %u" $D/oni-web-ask.desktop'
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
