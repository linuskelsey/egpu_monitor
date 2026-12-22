# eGPU Monitor

Hardware monitor for an AMD GPU, built for a Thunderbolt eGPU, for the Omarchy shell.

- **Bar widget:** GPU icon and temperature, coloured by tier. Hides itself while no GPU is present. Click for the full panel.
- **Omahub card:** the same panel as a card in the Omahub.
- **Panel:** VRAM bar, GPU load graph, core/memory clock and memory-controller load on one line, temperature graph, fan graph, Thunderbolt/PCIe link.

Temperature tiers: green below 75 °C, yellow from 75, orange from 80, red from 85.
Fan tiers: green below 1000 rpm, yellow from 1000, orange from 1200, red from 1400.

## How it works

Pure sysfs, no daemons and no extra permissions. `read-gpu.sh` reads
`/sys/class/drm/card*/device` for the first AMD GPU that exposes `gpu_busy_percent`
(amdgpu), plus its hwmon temperature and fan, and the Thunderbolt device name. It
samples every 1.5 s while the panel or card is open, every 5 s otherwise, and every 10 s
while no GPU is present. `gpu_busy_percent` is an instantaneous snapshot, so the script
averages a burst of 8 reads.

## Requirements

- Omarchy shell with plugin support
- An AMD GPU on the `amdgpu` driver

Polaris cards (RX 4xx/5xx) report an edge temperature only, and no live power draw. The panel shows only what the card reports.

## Install

    omarchy plugin add https://github.com/linuskelsey/egpu_monitor --enable

or clone into `~/.config/omarchy/plugins/io.github.linuskelsey.egpu-monitor/`, then
`omarchy restart shell`.

## License

MIT
