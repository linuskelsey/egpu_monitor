#!/usr/bin/env bash
# Prints key=value lines for the first AMD GPU that exposes gpu_busy_percent
# (the eGPU: the iGPU is Intel). Prints present=0 when none is there.
shopt -s nullglob
for d in /sys/class/drm/card[0-9]*/device; do
  [[ "$(cat "$d/vendor" 2>/dev/null)" == 0x1002 && -r "$d/gpu_busy_percent" ]] || continue
  echo "present=1"
  pci=$(basename "$(readlink -f "$d")")
  echo "pci=$pci"
  # gpu_busy_percent is an instantaneous snapshot (it flips 0 <-> 100 on bursty
  # loads), so average a short burst of reads into one steadier figure.
  sum=0; msum=0; n=0
  for _ in 1 2 3 4 5 6 7 8; do
    sum=$((sum + $(cat "$d/gpu_busy_percent" 2>/dev/null || echo 0)))
    msum=$((msum + $(cat "$d/mem_busy_percent" 2>/dev/null || echo 0)))
    n=$((n + 1)); sleep 0.05
  done
  echo "busy=$((sum / n))"
  echo "membusy=$((msum / n))"
  echo "vramUsed=$(cat "$d/mem_info_vram_used" 2>/dev/null)"
  echo "vramTotal=$(cat "$d/mem_info_vram_total" 2>/dev/null)"
  echo "gttUsed=$(cat "$d/mem_info_gtt_used" 2>/dev/null)"
  echo "sclk=$(sed -n 's/^[0-9]*: *\([0-9]*\)Mhz \*.*/\1/Ip' "$d/pp_dpm_sclk" 2>/dev/null)"
  echo "mclk=$(sed -n 's/^[0-9]*: *\([0-9]*\)Mhz \*.*/\1/Ip' "$d/pp_dpm_mclk" 2>/dev/null)"
  echo "sclkMax=$(sed -n 's/^[0-9]*: *\([0-9]*\)Mhz.*/\1/Ip' "$d/pp_dpm_sclk" 2>/dev/null | sort -n | tail -1)"
  for h in "$d"/hwmon/hwmon*; do
    echo "temp=$(cat "$h/temp1_input" 2>/dev/null)"
    echo "fan=$(cat "$h/fan1_input" 2>/dev/null)"
    echo "tempCrit=$(cat "$h/temp1_crit" 2>/dev/null)"
    echo "fanMax=$(cat "$h/fan1_max" 2>/dev/null)"
    echo "power=$(cat "$h/power1_average" 2>/dev/null)"
    echo "powerCap=$(cat "$h/power1_cap" 2>/dev/null)"
    break
  done
  echo "linkSpeed=$(cat "$d/current_link_speed" 2>/dev/null)"
  echo "linkWidth=$(cat "$d/current_link_width" 2>/dev/null)"
  echo "linkMaxSpeed=$(cat "$d/max_link_speed" 2>/dev/null)"
  # Processes holding this card open, from the kernel's DRM fdinfo (your own processes
  # only; others' fdinfo is unreadable). Only fds that point at /dev/dri are read,
  # which keeps the scan to about 0.1 s. One line per process:
  #   proc=pid|name|vramKiB|gttKiB|engineNs   (engineNs is cumulative busy time)
  # A client id seen through several fds, or inherited by a child, counts once.
  echo "ts=${EPOCHREALTIME/./}"
  while read -r pid vram gtt eng; do
    name=$(tr -cd '[:alnum:] ._+:-' < "/proc/$pid/comm" 2>/dev/null)
    echo "proc=$pid|${name:-?}|$vram|$gtt|$eng"
  done < <(find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/dri/*' 2>/dev/null | sed 's|/fd/|/fdinfo/|' |
    xargs -r grep -sH -E '^drm-(pdev|client-id|memory-vram|memory-gtt|engine-[a-z0-9_-]+):' 2>/dev/null |
    awk -v pci="$pci" '
      function flush() { if (mine && id != "" && !(id in seen)) { seen[id] = 1; v[pid] += vram; g[pid] += gtt; e[pid] += eng } }
      {
        c = index($0, ":"); fn = substr($0, 1, c - 1); rest = substr($0, c + 1)
        if (fn != cur) { flush(); cur = fn; pid = fn; sub(/^\/proc\//, "", pid); sub(/\/.*/, "", pid); mine = 0; id = ""; vram = 0; gtt = 0; eng = 0 }
        c = index(rest, ":"); key = substr(rest, 1, c - 1); val = substr(rest, c + 1); gsub(/^[ \t]+/, "", val)
        split(val, f, /[ \t]+/)
        if (key == "drm-pdev") mine = (f[1] == pci)
        else if (key == "drm-client-id") id = f[1]
        else if (key == "drm-memory-vram") vram = f[1]
        else if (key == "drm-memory-gtt") gtt = f[1]
        else if (key ~ /^drm-engine-/ && key !~ /capacity/) eng += f[1]
      }
      END { flush(); for (p in v) printf "%s %.0f %.0f %.0f\n", p, v[p], g[p], e[p] }')
  break
done
for t in /sys/bus/thunderbolt/devices/[0-9]*-[0-9]*; do
  [[ -r "$t/device_name" ]] || continue
  echo "tbName=$(cat "$t/device_name")"
  echo "tbAuth=$(cat "$t/authorized" 2>/dev/null)"
  break
done
exit 0
