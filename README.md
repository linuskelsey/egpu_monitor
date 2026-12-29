# eGPU Monitor

Hardware monitor for an AMD GPU, built for a Thunderbolt eGPU, for the Omarchy shell.

- **Bar widget:** GPU icon and temperature, coloured by tier. Hides itself while no GPU is present. Click for the full panel.
- **Omahub card:** the same panel as a card in the Omahub.
- **Panel:** VRAM bar, GPU load graph, core/memory clock and memory-controller load on one line, a list of the processes using the card (up to five, with load and VRAM), temperature graph, fan graph, Thunderbolt/PCIe link.

## Colour tiers

Green below the first tier, then yellow, orange and red. The defaults come from your
card, so they fit different hardware:

- **Temperature:** 33, 28 and 23 °C below the card's critical temperature (`temp1_crit`).
  For an RX 580 (108 °C) that is 75 / 80 / 85 °C.
- **Fan:** 62.5%, 75% and 87.5% of the card's maximum fan speed (`fan1_max`).
  For an RX 580 (1600 rpm) that is 1000 / 1200 / 1400 rpm.
- Cards that report neither fall back to 75 / 80 / 85 °C and 1000 / 1200 / 1400 rpm.
- The graphs scale to the same limits.

Override any tier in the widget's settings (`tempYellow`, `tempOrange`, `tempRed`,
`fanYellow`, `fanOrange`, `fanRed`). `0` means automatic. The Omahub card reads the
overrides from the bar widget's entry in `shell.json`, so the widget must be on the bar
for overrides to apply to the card.

## How it works

No daemons and no extra permissions. `read-gpu.sh` reads
`/sys/class/drm/card*/device` for the first AMD GPU that exposes `gpu_busy_percent`
(amdgpu), plus its hwmon temperature and fan, and the Thunderbolt device name. It
samples every 1.5 s while the panel or card is open, every 5 s otherwise, and every 10 s
while no GPU is present. `gpu_busy_percent` is an instantaneous snapshot, so the script
averages a burst of 8 reads.

The process list comes from the kernel's DRM `fdinfo`: for each open file under `/dev/dri`
the script reads the driver, PCI address, VRAM and GTT use and cumulative engine time of
that client. Per-process load is the card's busy percentage split by each process's share
of engine time since the previous sample, so it is approximate and appears from the second
sample on. Names are the kernel's process names (`comm`), never command lines. Only your
own processes are visible, and idle handles such as the compositor's are hidden.

## Requirements

- Omarchy shell with plugin support
- An AMD GPU on the `amdgpu` driver
- `bash` (already on every Omarchy system). No other dependencies.

Polaris cards (RX 4xx/5xx) report an edge temperature only, and no live power draw. The panel shows only what the card reports.

## Install

    omarchy plugin add https://github.com/linuskelsey/egpu_monitor --enable

or clone into `~/.config/omarchy/plugins/io.github.linuskelsey.egpu-monitor/`, then
`omarchy restart shell`.

## Uninstall

    omarchy plugin remove io.github.linuskelsey.egpu-monitor

or delete `~/.config/omarchy/plugins/io.github.linuskelsey.egpu-monitor/` and run
`omarchy restart shell`. The plugin stores no data of its own, so there is nothing else
to clean up. If you added it to the bar, remove its entry there too.

## Permissions

The plugin only reads sysfs (`/sys/class/drm`, `/sys/bus/thunderbolt`), the `fd`, `fdinfo`
and `comm` files under `/proc` of your own processes that have `/dev/dri` open, and, to
follow your tier overrides, `~/.config/omarchy/shell.json`. It never writes to your configuration.

## License

MIT
