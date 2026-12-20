#!/bin/bash
# Idle memory report for an installed test VM (docs/MAINTAINING.md → Idle memory).
# Runs INSIDE the VM as root. Copy it into output/vmshare/ first, then in the VM:
#   sudo mount -t 9p oniout /mnt && sudo bash /mnt/vm-mem-report.sh LABEL
# It writes mem-LABEL.txt next to itself (so back to output/vmshare/ on the host).
# Measure after a reboot and a fresh login, 3 minutes in, with nothing open.
label="${1:-now}"
out="$(dirname "$(readlink -f "$0")")/mem-$label.txt"
# The person logged in on the screen (their user services and processes)
uid="$(loginctl list-sessions --no-legend | awk '$4 == "seat0" {print $2; exit}')"
user="$(id -nu "${uid:-1000}" 2>/dev/null)"
tmp="$(mktemp)"
{
echo "== $(date) $(uptime)"
free -m
awk '/MemTotal|MemAvailable/{v[$1]=$2} END{printf "used (total-available): %d MB\n",(v["MemTotal:"]-v["MemAvailable:"])/1024}' /proc/meminfo
grep -E '^(MemFree|Cached|Shmem|Slab|SReclaimable|SUnreclaim|KernelStack|PageTables|AnonPages|VmallocUsed|Percpu|Unevictable|SwapTotal|SwapFree):' /proc/meminfo
echo "min_free_kbytes $(cat /proc/sys/vm/min_free_kbytes)  THP $(cat /sys/kernel/mm/transparent_hugepage/enabled)"

echo "== processes (KB): pss rss private-anon user pid command"
for p in /proc/[0-9]*; do
  r=$(awk '/^Pss:/{p=$2} /^Rss:/{r=$2} /^Anonymous:/{a=$2} END{print p, r, a}' "$p/smaps_rollup" 2>/dev/null); set -- $r
  [ -n "${1:-}" ] && [ "$1" -gt 0 ] || continue
  cmd=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null | cut -c1-140); [ -n "$cmd" ] || continue
  echo "$1 $2 $3 $(stat -c %U "$p") ${p#/proc/} $cmd"
done | sort -rn > "$tmp"
awk '{s+=$1; a+=$3} END{printf "total: PSS %d MB, private anon %d MB, %d processes\n", s/1024, a/1024, NR}' "$tmp"
head -60 "$tmp"
echo "== by user (pss anon, MB)"; awk '{s[$4]+=$1; a[$4]+=$3} END{for(u in s) printf "%s %d %d\n", u, s[u]/1024, a[u]/1024}' "$tmp" | sort -k2 -rn

echo "== biggest private mappings (KB) in DMS's shell (dms qs) and Hyprland"
for n in 'dms qs' Hyprland; do
  if [ "$n" = Hyprland ]; then pid=$(pgrep -x -u "${uid:-1000}" Hyprland | head -1)
  else pid=$(pgrep -u "${uid:-1000}" -f '^/usr/bin/dms qs -p /' | head -1); fi
  [ -n "$pid" ] || continue
  echo "-- $n ($pid), $(ls /proc/$pid/task | wc -l) threads"
  awk '/^[0-9a-f]+-[0-9a-f]+ /{name=($6==""?"[anon]":$6)} /^Anonymous:/{a[name]+=$2} END{for(k in a) if(a[k]>1024) printf "%8d %s\n", a[k], k}' /proc/$pid/smaps | sort -rn | head -6
done

echo "== cgroups: anon+kernel MB (page cache MB)"
find /sys/fs/cgroup -mindepth 1 -maxdepth 6 -name memory.stat | while read -r f; do
  [ -r "$f" ] || continue
  a=$(awk '$1=="anon"{a=$2} $1=="kernel"{k=$2} $1=="file"{f=$2} END{printf "%d %d", (a+k)/1048576, f/1048576}' "$f"); set -- $a
  [ "${1:-0}" -ge 3 ] && echo "$1 ($2) ${f#/sys/fs/cgroup/}" | sed 's|/memory.stat||'
done | sort -rn | head -30

echo "== shared memory: tmpfs (MB)"; df -m -t tmpfs --output=used,target | sort -rn | head -5
echo "== kernel slabs (MB)"; awk 'NR>2 {printf "%d %s\n", $3*$4/1048576, $1}' /proc/slabinfo | sort -rn | head -8
echo "== services running"; systemctl list-units --type=service --state=running --no-legend --plain | awk '{print $1}' | tr '\n' ' '; echo
echo "== $user's services running"; systemctl --user -M "$user@" list-units --type=service --state=running --no-legend --plain 2>/dev/null | awk '{print $1}' | tr '\n' ' '; echo
echo "== failed"; systemctl --failed --no-legend --plain; systemctl --user -M "$user@" --failed --no-legend --plain 2>/dev/null
echo "== sessions"; loginctl list-sessions --no-legend
echo "== boot"; systemd-analyze 2>/dev/null | head -1; systemd-analyze blame --no-pager 2>/dev/null | head -10
} > "$out" 2>&1
rm -f "$tmp"
echo "wrote $out"
