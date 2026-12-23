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
- click: any point of the whole bar widget opens the colour-first, single-column lmon popup; **Escape** closes; **Enter** or the button opens the full lmon TUI;
- theme: colours, typography, corners, padding and bar size follow Omarchy's `Commons.Color` / `Style` tokens;
- no text labels in the bar in the default `blocks` style.

![lmon in Omarchy: theme-aware gauges and themed popup](preview.png)

Public repository: [martiyanov/omarchy-lmon](https://github.com/martiyanov/omarchy-lmon).

Marketplace: [lmon — system pulse](https://plugins.omarchy.org/plugin.html?id=io.github.martiyanov.lmon).

## Dependencies

- Omarchy 4.5+ with Quickshell shell plugins.
- **No separate lmon install is required.** The plugin bundles the official
  lmon v1.57.3 Linux binaries for x86_64 and aarch64 in
  `vendor/lmon-v1.57.3/`, and `bin/lmon` picks the right one. The same
  `--once --json --cols` contract as the terminal lmon is used.
- If the bundled helper is unavailable, `bin/lmon` falls back to `lmon` in
  `PATH` for development. Otherwise the widget explains that the helper is
  unavailable and the popup button opens the upstream install guide.

The plugin still needs no manual download or `brew install`; add it and
enable it.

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

The popup is a single-column mini-lmon: every column selected by `cols`
becomes one compact row. The row reads **colour → shape → number**: an
eight-segment state-coloured bar and a state glyph (● ok, ◆ warning,
▲ critical/no-reply, ○ no sensor) come first, then the label and a small
value for checking. A summary line reports all good / warnings / critical. It is not
a grid of large numbers, a dashboard, or a history chart.

A short **`lmon →`** button launches the full TUI; Enter also launches it,
Escape closes. The popup uses the standard `KeyboardPanel`,
`Commons.Color.popups`, `Style.font`, `Style.cornerRadius` and spacing
tokens from Omarchy, so it follows the active theme. The configuration hint
was removed from the popup; this README is the source of truth for settings.

Colours follow lmon's actual JSON states: `ok`, `warning`, `critical`,
`no_sensor`, `no_reply`, `blank`. `no_reply` is shown as `...` in red and
`no_sensor` as `·` in the muted theme colour. If lmon fails, times out, or
returns invalid JSON, old values are cleared and the gauge shows an empty
urgent-tinted track; the tooltip explains the error.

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
