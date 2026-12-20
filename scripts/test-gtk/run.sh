#!/bin/bash
# Offline test of gtk-first-apply (ONI-167): a new account's first login turns on DMS's
# GTK colors once, with DMS's own gtk.sh. Fakes gsettings, dms and the adw-gtk3 themes.
#   scripts/test-gtk/run.sh [path/to/DMS/scripts/gtk.sh]
# Default gtk.sh: DMS's source in output/dms-src/quickshell, else the running DMS's (its dms.path).
set -u
R=$(cd "$(dirname "$0")/../.." && pwd)
GTK=${1:-$R/output/dms-src/quickshell/scripts/gtk.sh}
[ -f "$GTK" ] || GTK="$(cat "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/dms.path" 2>/dev/null)/scripts/gtk.sh"
[ -f "$GTK" ] || { echo "no DMS gtk.sh: pass its path" >&2; exit 2; }
S=$(mktemp -d); trap 'rm -rf "$S"' EXIT
mkdir -p "$S/bin"
for v in adw-gtk3 adw-gtk3-dark; do
    mkdir -p "$S/sys/themes/$v/gtk-3.0"
    printf 'window { color: red; }\n' > "$S/sys/themes/$v/gtk-3.0/gtk.css"
    cp "$S/sys/themes/$v/gtk-3.0/gtk.css" "$S/sys/themes/$v/gtk-3.0/gtk-dark.css"
done
cat > "$S/bin/gsettings" <<'G'
#!/bin/bash
f="$HOME/gsettings.txt"
case "$1" in
get) echo "'$(cat "$f" 2>/dev/null)'" ;;
set) echo "$4" > "$f"; echo "set $4" >> "$HOME/gsettings.log" ;;
esac
G
cat > "$S/bin/dms" <<'G'
#!/bin/bash
[ "$*" = "ipc call theme getMode" ] && cat "$HOME/mode"
# The icon step asks first and waits up to 2 minutes for an answer
[ "$*" = "ipc call settings get iconThemePerMode" ] && echo false
exit 0
G
chmod +x "$S/bin/"*
# A running DMS: the folder it unpacked its shell to, named in dms.path (no newline, like DMS)
mkdir -p "$S/rt" "$S/shell/scripts"; cp "$GTK" "$S/shell/scripts/gtk.sh"; printf '%s' "$S/shell" > "$S/rt/dms.path"
cp "$R/system_files/usr/libexec/oni-blue/gtk-first-apply" "$S/gfa"
pass=0; fail=0; ck(){ if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi; }
newhome(){ H=$S/home-$1; rm -rf $H; mkdir -p $H/.config/gtk-3.0 $H/.config/gtk-4.0 $H/.local/state/oni-blue; echo "x" > $H/.local/state/oni-blue/gtk-apply-pending; for g in 3 4; do printf '/* BEGIN DMS OVERRIDE */\n@define-color accent_color #4F8DF5;\n/* END DMS OVERRIDE */\n' > $H/.config/gtk-$g.0/dank-colors.css; done; echo "$2" > $H/mode; echo "$3" > $H/gsettings.txt; : > $H/gsettings.log; }
run(){ HOME=$H XDG_RUNTIME_DIR=$S/rt XDG_DATA_DIRS=$S/sys PATH=$S/bin:$PATH XDG_CONFIG_HOME= XDG_STATE_HOME= XDG_DATA_HOME= $S/gfa > $H/out.txt 2>&1; echo $? > $H/rc; }
echo "== A: new account, light mode"
newhome A light adw-gtk3-dark; run; tail -2 $H/out.txt
ck "marker removed" '[ ! -e $H/.local/state/oni-blue/gtk-apply-pending ]'
ck "gtk-theme is adw-gtk3" '[ "$(cat $H/gsettings.txt)" = adw-gtk3 ]'
ck "set once, no reset (theme was wrong)" '[ "$(paste -sd, $H/gsettings.log)" = "set adw-gtk3" ]'
ck "gtk-3.0/gtk.css or gtk-4.0/gtk.css imports dank-colors" 'grep -qs dank-colors $H/.config/gtk-3.0/gtk.css $H/.config/gtk-4.0/gtk.css'
ck "DMS-made copies with .dms-copy" '[ -f $H/.local/share/themes/adw-gtk3/.dms-copy ] && [ -f $H/.local/share/themes/adw-gtk3-dark/.dms-copy ]'
ck "DMS's later patch says current (exit 3)" 'HOME=$H XDG_DATA_HOME= XDG_CONFIG_HOME= XDG_DATA_DIRS=$S/sys bash $GTK $H/.config patch true >/dev/null 2>&1; [ $? = 3 ]'
ck "DMS's patch for dark mode works (exit 0)" 'HOME=$H XDG_DATA_HOME= XDG_CONFIG_HOME= XDG_DATA_DIRS=$S/sys bash $GTK $H/.config patch false >/dev/null 2>&1; [ $? = 0 ]'
echo "== B: a second run (marker back) changes nothing"
rm -rf $H/cfg.before; cp -a $H/.config $H/cfg.before; cp $H/gsettings.log $H/gs.before; echo x > $H/.local/state/oni-blue/gtk-apply-pending; run
ck "no config change" 'diff -r $H/cfg.before $H/.config >/dev/null'
ck "no gsettings change" 'diff $H/gs.before $H/gsettings.log >/dev/null'
ck "marker removed again" '[ ! -e $H/.local/state/oni-blue/gtk-apply-pending ]'
echo "== C: the person picked another GTK theme"
newhome C light Adwaita-dark; run
ck "theme kept" '[ "$(cat $H/gsettings.txt)" = Adwaita-dark ] && [ ! -s $H/gsettings.log ]'
ck "no gtk.css written" '[ ! -e $H/.config/gtk-3.0/gtk.css ] && [ ! -e $H/.config/gtk-4.0/gtk.css ]'
echo "== D: new account, dark mode (theme already right: reload via DMS's reset)"
newhome D dark adw-gtk3-dark; run
ck "gtk-theme is adw-gtk3-dark" '[ "$(cat $H/gsettings.txt)" = adw-gtk3-dark ]'
ck "set away and back (adw-gtk3 then adw-gtk3-dark)" '[ "$(paste -sd, $H/gsettings.log)" = "set adw-gtk3,set adw-gtk3-dark" ]'
echo "== E: DMS's IPC never answers: nothing applied"
newhome E "" adw-gtk3-dark; run
ck "nothing touched, exit 0" '[ "$(cat $H/rc)" = 0 ] && [ ! -s $H/gsettings.log ] && [ ! -d $H/.local/share/themes ]'
echo "== F: gtk.css already set up"
newhome F light adw-gtk3-dark; echo '@import url("dank-colors.css");' > $H/.config/gtk-4.0/gtk.css; run
ck "nothing touched" '[ ! -s $H/gsettings.log ] && [ ! -d $H/.local/share/themes ]'
echo "== G: no DMS script (DMS moved it, or names no folder)"
rm "$S/shell/scripts/gtk.sh"
newhome G light adw-gtk3-dark; run
ck "exits 0, nothing touched, marker gone" '[ "$(cat $H/rc)" = 0 ] && [ ! -s $H/gsettings.log ] && [ ! -e $H/.local/state/oni-blue/gtk-apply-pending ]'
rm "$S/rt/dms.path"; newhome G2 light adw-gtk3-dark; run
ck "no dms.path: exits 0, nothing touched" '[ "$(cat $H/rc)" = 0 ] && [ ! -s $H/gsettings.log ]'
echo "== $pass passed, $fail failed"
[ "$fail" = 0 ]
