#!/usr/bin/env bash
# Prints key=value lines for the first AMD GPU that exposes gpu_busy_percent
# (the eGPU: the iGPU is Intel). Prints present=0 when none is there.
shopt -s nullglob
for d in /sys/class/drm/card[0-9]*/device; do
  [[ "$(cat "$d/vendor" 2>/dev/null)" == 0x1002 && -r "$d/gpu_busy_percent" ]] || continue
  echo "present=1"
  echo "pci=$(basename "$(readlink -f "$d")")"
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
  break
done
for t in /sys/bus/thunderbolt/devices/[0-9]*-[0-9]*; do
  [[ -r "$t/device_name" ]] || continue
  echo "tbName=$(cat "$t/device_name")"
  echo "tbAuth=$(cat "$t/authorized" 2>/dev/null)"
  break
done
exit 0
