#!/bin/bash
# Runs as oni, from check-slicers.sh (scripts/vm-checks): the commands the image ships.
set -u
B=/usr/libexec/oni-blue/bin
cd /tmp || exit 1
pass=0 fail=0
ok()  { echo "PASS $*"; pass=$((pass+1)); }
bad() { echo "FAIL $*"; fail=$((fail+1)); }
gc()  { [ -s "$1" ] && [ "$(stat -c %s "$1")" -gt 2000 ] && grep -q '^G1' "$1"; }

python3 - > /tmp/cube.stl <<'EOF'
s = 20.0
v = [(x*s, y*s, z*s) for x in (0, 1) for y in (0, 1) for z in (0, 1)]
f = [(0,2,1),(1,2,3),(4,5,6),(5,7,6),(0,1,4),(1,5,4),(2,6,3),(3,6,7),(0,4,2),(2,4,6),(1,3,5),(3,7,5)]
print("solid cube")
for a, b, c in f:
    print(" facet normal 0 0 0\n  outer loop")
    for i in (a, b, c): print("   vertex %g %g %g" % v[i])
    print("  endloop\n endfacet")
print("endsolid cube")
EOF
mkdir -p /tmp/w "/tmp/with space" ~/print
cp /tmp/cube.stl /tmp/w/; cp /tmp/cube.stl "/tmp/with space/"; cp /tmp/cube.stl ~/print/
echo "display: DISPLAY=${DISPLAY:-none} WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-none}"

for n in prusa-slicer orca-slicer bambu-studio CuraEngine openscad; do
    p=$(command -v $n) && ok "$n on PATH ($p)" || bad "$n not on PATH"
done

# PrusaSlicer
rm -f /tmp/p1.gcode; t=$(date +%s)
prusa-slicer --export-gcode -o /tmp/p1.gcode /tmp/cube.stl >/tmp/p1.log 2>&1; rc=$?
gc /tmp/p1.gcode && [ $rc = 0 ] && ok "prusa: /tmp model -> /tmp gcode ($(( $(date +%s) - t )) s, waited for it)" || { bad "prusa /tmp rc=$rc"; tail -5 /tmp/p1.log; }
(cd /tmp/w && rm -f out.gcode && prusa-slicer --export-gcode cube.stl -o out.gcode >/tmp/p2.log 2>&1); rc=$?
gc /tmp/w/out.gcode && [ $rc = 0 ] && ok "prusa: relative paths in /tmp/w" || { bad "prusa relative rc=$rc"; tail -5 /tmp/p2.log; }
rm -f "/tmp/with space/o.gcode"
prusa-slicer --export-gcode --output="/tmp/with space/o.gcode" "/tmp/with space/cube.stl" >/tmp/p3.log 2>&1; rc=$?
gc "/tmp/with space/o.gcode" && [ $rc = 0 ] && ok "prusa: a folder with a space, --output=" || { bad "prusa space rc=$rc"; tail -5 /tmp/p3.log; }
(cd ~/print && rm -f c.gcode && prusa-slicer --export-gcode cube.stl -o c.gcode >/tmp/p4.log 2>&1); rc=$?
gc ~/print/c.gcode && [ $rc = 0 ] && ok "prusa: home folder" || { bad "prusa home rc=$rc"; tail -5 /tmp/p4.log; }
prusa-slicer --export-gcode -o /tmp/x.gcode /tmp/missing.stl >/dev/null 2>&1; rc=$?
[ $rc != 0 ] && ok "prusa: a missing model fails (rc=$rc)" || bad "prusa: missing model returned 0"
if [ -d /mnt/slicetest ]; then
    cp /tmp/cube.stl /mnt/slicetest/; rm -f /mnt/slicetest/m.gcode
    # PrusaSlicer takes -o PATH only (-oPATH prints its help): OpenSCAD below tries that form
    (cd /mnt/slicetest && prusa-slicer --export-gcode cube.stl -o /mnt/slicetest/m.gcode >/tmp/p6.log 2>&1); rc=$?
    gc /mnt/slicetest/m.gcode && [ $rc = 0 ] && ok "prusa: in /mnt (a link to /var/mnt)" || { bad "prusa /mnt rc=$rc"; tail -5 /tmp/p6.log; }
fi
grep -q '^; layer_height = 0.3' /tmp/p1.gcode 2>/dev/null; prusa-slicer --export-gcode --layer-height 0.3 -o /tmp/p5.gcode /tmp/cube.stl >/dev/null 2>&1
grep -q 'layer_height = 0.3' /tmp/p5.gcode && ok "prusa: settings on the command line apply" || bad "prusa: --layer-height ignored"

# OrcaSlicer: it refuses its bare defaults, so as its wiki says: a printer and a process file
rm -rf /tmp/orca; mkdir -p /tmp/orca
orca-slicer --export-settings /tmp/orca/full.json /tmp/cube.stl >/tmp/o0.log 2>&1 && [ -s /tmp/orca/full.json ] \
    && ok "orca: exports its settings to /tmp" || bad "orca: --export-settings"
python3 - <<'P'
import json
f = json.load(open('/tmp/orca/full.json'))
f['layer_change_gcode'] = 'G92 E0\n' + (f.get('layer_change_gcode') or '')
for t in ('machine', 'process'):
    g = dict(f, type=t, name='Agent ' + t, **{'from': 'User'}); g.pop('inherits', None)
    json.dump(g, open('/tmp/orca/%s.json' % t, 'w'))
P
orca-slicer --load-settings "/tmp/orca/process.json;/tmp/orca/machine.json" --slice 0 --outputdir /tmp/orca /tmp/cube.stl >/tmp/o1.log 2>&1; rc=$?
gc /tmp/orca/plate_1.gcode && [ $rc = 0 ] && ok "orca: printer + process files, model in /tmp -> /tmp/orca/plate_1.gcode" || { bad "orca rc=$rc"; grep -m3 -i 'error\|requires' /tmp/o1.log; }

# Bambu Studio
if flatpak info com.bambulab.BambuStudio >/dev/null 2>&1; then
    rm -rf /tmp/bambu; mkdir -p /tmp/bambu
    bambu-studio --slice 0 --outputdir /tmp/bambu /tmp/cube.stl >/tmp/b1.log 2>&1; rc=$?
    g=$(ls /tmp/bambu/*.gcode 2>/dev/null | head -1)
    [ -n "$g" ] && gc "$g" && ok "bambu: /tmp model -> /tmp/bambu (rc=$rc)" || { bad "bambu rc=$rc"; tail -8 /tmp/b1.log; ls /tmp/bambu; }
else echo "SKIP bambu (not installed yet)"; fi

# Cura's engine
if flatpak info com.ultimaker.cura >/dev/null 2>&1; then
    CuraEngine help >/tmp/c0.log 2>&1; grep -q 'Engine version' /tmp/c0.log && ok "cura: CuraEngine runs ($(grep -o 'version [0-9.]*' /tmp/c0.log))" || { bad "cura: CuraEngine"; tail -5 /tmp/c0.log; }
    rm -f /tmp/c1.gcode; R=/app/cura/share/cura/resources
    (cd /tmp/w && CuraEngine slice -j $R/definitions/creality_ender3.def.json -e0 -j $R/extruders/creality_base_extruder_0.def.json \
        -s roofing_layer_count=0 -s flooring_layer_count=0 -l cube.stl -o /tmp/c1.gcode >/tmp/c1.log 2>&1); rc=$?
    gc /tmp/c1.gcode && [ $rc = 0 ] && ok "cura: CuraEngine slices a relative model to /tmp" || { bad "cura slice rc=$rc"; grep -m3 '\[error\]' /tmp/c1.log | cut -c1-200; }
else echo "SKIP cura (not installed yet)"; fi

# Not installed
out=$(openscad --version 2>&1); rc=$?
if flatpak info org.openscad.OpenSCAD >/dev/null 2>&1; then
    echo 'cube([20, 20, 10]); translate([10, 10, 10]) cylinder(h = 10, r = 5);' > /tmp/w/part.scad
    (cd /tmp/w && rm -f part.stl && openscad -o part.stl part.scad >/tmp/s1.log 2>&1); rc=$?
    grep -q 'facet normal' /tmp/w/part.stl 2>/dev/null && [ $rc = 0 ] && ok "openscad: .scad -> .stl in /tmp/w ($(echo "$out" | head -1))" || { bad "openscad rc=$rc"; tail -3 /tmp/s1.log; }
    if [ -d /mnt/slicetest ]; then
        (cd /tmp/w && rm -f /mnt/slicetest/part.stl && openscad -o/mnt/slicetest/part.stl part.scad >/tmp/s2.log 2>&1); rc=$?
        grep -q 'facet normal' /mnt/slicetest/part.stl 2>/dev/null && [ $rc = 0 ] && ok "openscad: -o with the path attached, into /mnt" || { bad "openscad -o/mnt rc=$rc"; tail -3 /tmp/s2.log; }
    fi
    rm -f /tmp/p6.gcode; prusa-slicer --export-gcode -o /tmp/p6.gcode /tmp/w/part.stl >/dev/null 2>&1
    gc /tmp/p6.gcode && ok "openscad -> prusa-slicer: the model an agent wrote slices" || bad "slicing the openscad part"
else [ $rc = 127 ] && echo "$out" | grep -q Bazaar && ok "openscad not installed: says where to get it (rc 127)" || bad "openscad message rc=$rc: $out"; fi

# A desktop app (Claude Desktop, an MCP server it starts) gets the systemd user environment
systemctl --user show-environment | grep -q '^PATH=.*/usr/libexec/oni-blue/bin' && ok "desktop apps' PATH has the commands" || echo "NOTE user manager PATH: $(systemctl --user show-environment | grep ^PATH)"
rm -f /tmp/m1.gcode
systemd-run --user --wait --pipe --quiet -- sh -c 'prusa-slicer --export-gcode -o /tmp/m1.gcode /tmp/cube.stl' >/dev/null 2>&1
gc /tmp/m1.gcode && ok "a process started like a desktop app slices" || bad "desktop-started slice"
echo "RESULT $pass passed, $fail failed"
