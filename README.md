# lmon — system pulse for Omarchy

<img align="right" width="64" height="64" src="icon.svg" alt="">

**See what’s happening at a glance.**

lmon keeps the system metrics you care about right in your Omarchy bar.
Colour first, shape next, numbers when you need the details.

A small Omarchy shell plugin that puts lmon in the bar and opens a compact
lmon-style popup on click. It is intentionally thin: lmon remains the source
of truth.

- bar: **any number of five-segment gauges, chosen with `items` — CPU and MEM by default**;
- fill: each gauge fills bottom-up, 100% = every segment;
- hover: one tooltip for the whole bar widget, listing every displayed indicator (`CPU: 27% (ok) · MEM: 58% (ok) — click for details`);
- click: any point of the whole bar widget opens the bright, colour-coded lmon popup; **Escape** closes; **Enter** or the button opens the full lmon TUI;
- popup: status banner plus a 2×4 grid of metric tiles with plain-language labels, large values, eight-segment bars and `OK` / `WARN` / `ALERT` / `N/A` badges;
- theme: typography, corners, padding and bar size follow Omarchy's `Style` tokens; semantic state colours adapt to light and dark surfaces (see below);
- no text labels in the bar in the default `blocks` style.

![lmon in Omarchy: a colour-coded system pulse popup on the jade wallpaper](preview.png)

Public repository: [martiyanov/omarchy-lmon](https://github.com/martiyanov/omarchy-lmon).

Marketplace: [lmon — system pulse](https://plugins.omarchy.org/plugin.html?id=io.github.martiyanov.lmon).

## Dependencies

- Omarchy 4.5+ with Quickshell shell plugins.
- **No separate lmon install or manual setup is required.** The plugin bundles the official
  lmon v1.57.4 Linux binaries for x86_64 and aarch64 in
  `vendor/lmon-v1.57.4/`, and `bin/lmon` picks the right one. The same
  `--once --json --cols` contract as the terminal lmon is used. SHA-256 digests
  of the two unpacked Linux executables are hosted with the
  [lmon v1.57.4 release](https://github.com/martiyanov/lmon/releases/download/v1.57.4/lmon_linux_executables.sha256)
  (source commit `27f01f6e5c6de7f3d0b513d37184d25e7e34bcb4`) and copied to
  `vendor/lmon-v1.57.4/lmon_linux_executables.sha256`.
- If the bundled helper is unavailable, `bin/lmon` falls back to `lmon` in
  `PATH` for development. Otherwise the widget explains that the helper is
  unavailable and the popup button opens the upstream install guide.

The plugin still needs no manual download, no PATH change and no extra
package install; one standard Omarchy command installs and enables it, and the
bundled helper starts automatically.

## Install from git

```sh
omarchy plugin add https://github.com/martiyanov/omarchy-lmon.git --enable
```

## Remove

```sh
omarchy plugin remove io.github.martiyanov.lmon
```

Or use **Super + Space → Setup → Plugins**.

## Settings

Settings are Omarchy's own per-widget settings, stored inline in
`~/.config/omarchy/shell.json` under the `bar.layout.right` entry with
`"id": "io.github.martiyanov.lmon"`. Change them live with the official
command:

```sh
omarchy bar set io.github.martiyanov.lmon style text   # optional numeric style
omarchy bar set io.github.martiyanov.lmon style blocks # default graphical style
omarchy bar set io.github.martiyanov.lmon items CLM    # CPU, load average, memory
omarchy bar set io.github.martiyanov.lmon cols NGCLMTUS
omarchy bar set io.github.martiyanov.lmon interval 5
omarchy bar get io.github.martiyanov.lmon style
```

| Key | Default | Meaning |
|-----|---------|---------|
| `items` | `CM` | lmon column letters shown in the bar (for example `CM`, `CLM`, `CMN`). Default is **CPU + memory**. |
| `style` | `blocks` | `blocks` = graphical vertical gauges (default); `text` = optional numbers with names (`CPU 27%  MEM 58%`). |
| `cols` | `NGCLMTUS` | lmon columns shown in the popup. Default: network, gateway, CPU, load, memory, temperature, disk and swap (all eight). |
| `interval` | `5` | Poll interval in seconds (1–60). |

The plugin requests the union of `cols` and `items` once per interval, so the
bar and popup share one measurement. The bar renders all chosen indicators as one hit target and one tooltip.

`items` is a string of lmon column letters — one letter per indicator in the
bar. `CM` is the default pair; add letters to show more, for example
`omarchy bar set io.github.martiyanov.lmon items NGCLMTUS` for all eight default columns. The value is stored in
`~/.config/omarchy/shell.json` under the `bar.layout` entry for this widget.

### Graphical bars (`style=blocks`, default)

Every item uses a five-segment vertical gauge, filled from the bottom to the
top. 100% fills all five segments; 0% leaves only the track visible. The
filled colour is the state colour from lmon: normal uses the theme
`accent`, warning uses `warning`, critical/no-reply uses `urgent`, and
no-sensor/blank uses `muted`. The track uses the theme foreground with low
alpha. No labels are drawn in the bar. Hover the gauge to get the expanded
text tooltip (`CPU: 27% (ok)`, `MEM: 58% (warning)`, etc.).

Percentage metrics (`C` CPU, `M` memory, `S` swap, `U` disk, `I` iowait,
`P` GPU, `B` battery, `F` fan) fill by percentage. For non-percentage
columns the gauge maps the lmon state to a rough level; use `style=text` if
you need an exact numeric value for those in the bar.

### Popup

The popup is a compact, colour-coded system dashboard. A bright status banner
reports **All good**, **Worth checking**, or **Needs attention**, with a count
such as `2 warnings · 6 OK`. Below it, the selected `cols` become a 2×4 grid of
metric tiles in the configured order.

Each tile has a plain-language label, a large value, an eight-segment bar, and
an explicit status badge: `OK` (green), `WARN` (amber), `ALERT` (red, critical
or no reply), or `N/A` (muted slate, no sensor). A small dot and tinted tile
repeat the same colour. The top-right corner shows the local time of the sample.

A short **`lmon →`** button launches the full TUI; Enter also launches it,
Escape closes. The popup uses the standard `KeyboardPanel`, `Style.font`,
`Style.cornerRadius` and spacing tokens from Omarchy. Its surface uses
`Commons.Color.popups`. State colours are semantic and adaptive: on a dark
surface they are bright green / amber / red, and on a light surface they switch
to deeper, high-contrast versions (`#00462f`, `#673900`, `#861227`). The bar
widget reads the luminance of `bar.barForeground` — the bar's contrast colour
for a transparent background — so it also stays readable over light wallpaper.
The configuration hint was removed from the popup; this README is the source
of truth for settings.

State names come from lmon's actual JSON: `ok` is green, `warning` amber,
`critical` and `no_reply` red, and `no_sensor` / `blank` muted slate.
`no_reply` is shown as `...`, `no_sensor` as `·`. If lmon fails, times out, or
returns invalid JSON, old values are cleared and the status message explains
the error.

Example canonical `shell.json` fragment:

```json
"right": [
  { "id": "io.github.martiyanov.lmon", "style": "blocks", "items": "CM" }
]
```

**Super + Space → Setup → Plugins** enables/disables the plugin and adds it.
Per-widget options are changed with `omarchy bar set` or by editing
`~/.config/omarchy/shell.json`; there is no separate settings window.

## JSON contract check

```sh
./check-contract.sh
```

The plugin expects `time`, `exit_code` and `columns[].{id,head,value,state}`
from `lmon --once --json --no-hints`. No ANSI output is parsed.

## Compatibility

Omarchy 4.5/4.6 (Quattro). Check with:

```sh
omarchy-shell shell rescanPlugins
omarchy plugin list --json
qs log -p "$OMARCHY_PATH/shell" --tail 100
```

See `../OMARCHY.md` for the research notes and checklist.

## License

MIT. See [LICENSE](LICENSE).
