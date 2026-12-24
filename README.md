# lmon — system pulse for Omarchy

<img align="right" width="64" height="64" src="icon.svg" alt="">

**See what’s happening at a glance.** Calm when everything is fine. Loud only when something needs attention.

lmon keeps the system metrics you care about right in your Omarchy bar.
Colour first, shape next, numbers when you need the details.

A small Omarchy shell plugin that puts lmon in the bar and opens a compact
lmon-style popup on click. It is intentionally thin: lmon remains the source
of truth.

- bar: **five segment gauges by default — CPU, memory, network latency, CPU temperature, disk**;
- click: any point of the whole bar widget opens the new calm / attention popup; **Escape** closes; **Enter** or the button opens the full lmon TUI;
- popup: a compact dashboard built around relationships: one CPU + temperature block with shared history, a RAM → Swap → Disk chain, and a You → Gateway → Internet route with ping history;
- normal state is muted; **only an indicator that crosses a threshold becomes a large coloured card**, with a plain-language sentence naming the culprit;
- history: the last 30 samples are kept in memory for CPU, temperature, gateway and internet latency;
- theme: typography, corners, padding and bar size follow Omarchy's `Style` tokens; semantic state colours adapt to light and dark surfaces (see below);
- no text labels in the bar in the default `blocks` style; no separate settings window.

![lmon in Omarchy: the compact All-clear popup on the jade wallpaper, with a five-column bar](preview.png)

Public repository: [martiyanov/omarchy-lmon](https://github.com/martiyanov/omarchy-lmon).

Marketplace: [lmon — system pulse](https://plugins.omarchy.org/plugin.html?id=io.github.martiyanov.lmon).

The design rules behind the popup — sources, the four visual channels, and the list of things we refuse to do — live in [CONCEPT.md](CONCEPT.md).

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
omarchy bar set io.github.martiyanov.lmon items CMNTU  # the default five
omarchy bar set io.github.martiyanov.lmon cols NGCLMITUS
omarchy bar set io.github.martiyanov.lmon interval 5
omarchy bar get io.github.martiyanov.lmon style
```

| Key | Default | Meaning |
|-----|---------|---------|
| `items` | `CMNTU` | lmon column letters shown in the bar. Default: **CPU, Memory, Network, CPU temperature, Disk** (five columns). |
| `style` | `blocks` | `blocks` = graphical vertical gauges (default); `text` = optional numbers with names (`CPU 27%  MEM 58%`). |
| `cols` | `NGCLMITUS` | lmon columns available to the popup. Default: network, gateway, CPU, load, memory, iowait, temperature, disk and swap. |
| `interval` | `5` | Poll interval in seconds (1–60). |

The plugin requests the union of `cols` and `items` once per interval, so
the bar and popup share one measurement. The bar renders all chosen
indicators as one hit target and one tooltip.

`items` is a string of lmon column letters — one letter per indicator in the
bar. The default is five columns: `CMNTU` (CPU, Memory, NET, CPU temperature,
Disk). You can change it, for example
`omarchy bar set io.github.martiyanov.lmon items NG` for network and gateway only.

### Graphical bars (`style=blocks`, default)

Every item uses a five-segment vertical gauge, filled from the bottom to the
top. 100% fills all five segments; 0% leaves only the track visible. The
filled colour is the state colour from lmon: normal is muted, warning amber,
critical/no-reply urgent, and no-sensor/blank muted slate. No labels are
drawn in the bar. Hover the gauge to get the expanded text tooltip
(`CPU: 27% (ok)`, `MEM: 58% (warning)`, etc.).

Percentage metrics (`C` CPU, `M` memory, `S` swap, `U` disk, `I` iowait,
`P` GPU, `B` battery, `F` fan) fill by percentage. For non-percentage
columns the gauge maps the lmon state to a rough level; use `style=text` if
you need an exact numeric value for those in the bar.

### Popup

The popup is a compact system pulse, not a wall of cards. Its layout follows
related signals:

- **CPU** — usage, CPU temperature, load and the 60-second usage/temperature
  graph share one block. When CPU is over a threshold, this block becomes the
  large attention card: a thermometer, one big value, the limit sentence,
  CPU usage fill, `CPU waiting on input/output`, load and a two-line history
  on the same time axis.
- **Memory chain** — `RAM → Swap → Disk` in one row. Swap is labelled
  **on disk**, Disk **root volume**. The arrows make the relationship clear:
  swap is where memory spills to disk.
- **Network route** — `You → Gateway → Internet`, with the latency attached
  to the hop it belongs to. Below it is the shared ping history: solid
  Internet, dashed Gateway, 50 ms threshold line.
- **Other** — any non-default columns you add (`GPU`, `Battery`, `Fan`, disk
  latency, queues, RX/TX, …) appear in a compact secondary list.

At the top, one line states the verdict. In the normal state it is **All
clear**; if something is wrong it names the culprit, for example
`CPU temperature is high` or `CPU usage is high`. When several indicators
are out of range the rest are counted (`+N more`).

Each metric's state is shown by **colour and a shape** (● ok, ◆ warning,
▲ critical, ○ no data) plus its **fill**. The old `OK` / `WARN` / `ALERT`
text badges are gone; the state is not carried by colour alone. Normal state
is deliberately muted: the popup should be quiet until a threshold is
crossed. The top-right corner shows the local sample time.

A short **`lmon →`** button launches the full TUI; Enter also launches it,
Escape closes. The popup uses the standard `KeyboardPanel`, `Style.font`,
`Style.cornerRadius` and spacing tokens from Omarchy.

### Thresholds and labels

Limit text and chart bands follow lmon 1.57.4's three-level defaults.
The JSON state is the source of truth: with the default `green/yellow/red`
marks, `warning` starts above yellow and `critical` at red. For example,
NET is `50 / 150 / 300 ms` — the warning threshold is 150 ms and the critical
one is 300 ms — CPU is `50 / 80 / 100`, temperature `60 / 75 / 90`, disk
`80 / 90 / 100`, swap `30 / 70 / 100`, iowait `5 / 20 / 50`, gateway
`10 / 50 / 100`. The ping graph expands its scale when a value exceeds the
critical mark (e.g. 803 ms on a 950 ms scale) and always shows its limits.

### History

The BarWidget keeps the last **30** sampled values in memory for the
columns present in the response (CPU `C`, temperature `T`, gateway `G` and
internet `N` are drawn). History is local and in-memory only; it starts
again when the shell restarts. The graph caption shows how many samples are
available (`last 18 samples`, `last 18 pings`), so a short history is never
presented as a full one.

### Colours and accessibility

State colours are semantic and adaptive: on a dark surface they are bright
green / amber / red, and on a light surface they switch to deeper,
high-contrast versions. The bar widget reads the luminance of
`bar.barForeground` — the bar's contrast colour for a transparent
background — so it also stays readable over light wallpaper. Normal state
uses a muted green; the saturated green is reserved for the active
attention card.

State names come from lmon's actual JSON: `ok` is green, `warning` amber,
`critical` and `no_reply` red, and `no_sensor` / `blank` muted slate.
`no_reply` is shown as `...`, `no_sensor` as `·`. If lmon fails, times out,
or returns invalid JSON, old values are cleared and the status message
explains the error.

Example canonical `shell.json` fragment:

```json
"right": [
  { "id": "io.github.martiyanov.lmon", "style": "blocks", "items": "CMNTU" }
]
```

**Super + Space → Setup → Plugins** enables/disables the plugin and adds it.
Per-widget options are changed with `omarchy bar set` or by editing
`~/.config/omarchy/shell.json`; there is no separate settings window.

### Updating while developing

After copying new plugin files into place, call

```sh
omarchy-restart-shell
```

A plain `omarchy-shell shell reloadPlugins` updates the registry but, in the
current Omarchy 4.6 shell, does not re-read an already loaded `Panel.qml`.
The full restart is the supported way to load fresh plugin code.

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

## License

MIT. See [LICENSE](LICENSE).
