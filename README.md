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
- popup: a compact dashboard with a per-sample CPU usage histogram, a RAM · Swap · Disk group and a You → Gateway → Internet check row with a ping histogram;
- normal state is muted; **only an indicator that crosses a threshold becomes a large coloured card**, with a plain-language sentence naming the culprit;
- history: the last 30 samples are kept in memory for CPU usage, gateway and internet latency; temperature is shown as a current value (and thermometer when it matters);
- theme: typography, corners, padding and bar size follow Omarchy's `Style` tokens; semantic state colours adapt to light and dark surfaces (see below);
- language: popup labels, error text and hover tooltips follow the selected Omarchy language via `Commons.I18n.language`; Russian (`ru`) is included, English is the fallback, and switching language updates the open plugin live;
- no text labels in the bar in the default `blocks` style; no separate settings window.

![lmon in Omarchy: the real popup, anchored at the upper right under the bar, with 30-sample CPU and ping histograms](preview.png)

This is a real full-screen capture (nothing is re-composed or centered): the
popup sits where the plugin actually opens it, below the bar on the right.
[Close-up](docs/popup-closeup.png) · [Russian localization](docs/preview-ru.png).
The marketplace uses the animated `preview.gif` as its root preview (full view
→ close-up) and keeps the static screenshot available via its
Animation / Screenshot switcher.

Public repository: [martiyanov/omarchy-lmon](https://github.com/martiyanov/omarchy-lmon).

Marketplace: [lmon — system pulse](https://plugins.omarchy.org/plugin.html?id=io.github.martiyanov.lmon).

The design rules behind the popup — sources, the four visual channels, and the list of things we refuse to do — live in [CONCEPT.md](CONCEPT.md).

## Dependencies

- Omarchy 4.5+ with Quickshell shell plugins.
- **No separate lmon install or manual setup is required.** On first load,
  BarWidget starts a dedicated setup process that runs
  `Scripts/install-lmon.sh` (bounded by `timeout` at 180 s). It downloads the
  official lmon v1.57.4 Linux release for x86_64 or aarch64 from GitHub,
  verifies the published SHA-256 of both the tarball and the executable, and
  installs it to `${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-lmon/lmon`.
  Setup is separate from measurement: polling starts only after setup exits
  successfully. On failure the popup explains the problem and its button says
  **Retry**; there is no automatic download attempt every 5 s. Later runs
  reuse the verified binary. The terminal button and Enter are refused until
  setup has verified the helper; if the helper later disappears, polling clears
  readiness and shows Retry so setup can run again. The `--once --json --cols`
  contract is unchanged. This first download needs network access (about
  3.7 MB once); no PATH change or package-manager step is involved.
- The pinned digests are also listed with the
  [lmon v1.57.4 release](https://github.com/martiyanov/lmon/releases/download/v1.57.4/lmon_linux_executables.sha256)
  (source commit `27f01f6e5c6de7f3d0b513d37184d25e7e34bcb4`) and recorded in
  `vendor/lmon-v1.57.4/lmon_linux_executables.sha256`.

The plugin still needs no manual download, no PATH change and no extra
package install; one standard Omarchy command installs and enables it, and the
official helper sets itself up on first use.

## Install from git

```sh
omarchy plugin add https://github.com/martiyanov/omarchy-lmon.git --enable
```

## Remove

```sh
omarchy plugin remove io.github.martiyanov.lmon
```

Or use **Super + Space → Setup → Plugins**.

The downloaded helper remains in
`${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-lmon/lmon` (about 3.7 MB) until
you remove that directory yourself; `omarchy plugin remove` does not delete it.

## Language

Visible plugin strings use Omarchy's selected language (`Commons.I18n.language`),
read from `~/.config/omarchy/language`. Russian is included: section headings,
summary and alert sentences, thresholds, memory/network labels, history
captions (with Russian plural forms), errors and bar hover text. Every lookup
falls back to English for other languages. A language switch triggers a live
UI update; no shell restart is needed.

![lmon popup in Russian: «Всё в порядке», «ПАМЯТЬ И ДИСК», «ПРОВЕРКА СЕТИ», «последние 30 замеров»](docs/preview-ru.png)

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
drawn in the bar. Hover the gauge for a vertical tooltip — one metric per
line, top to bottom, then a click hint (for example `CPU: 27% (ok)`).

Percentage metrics (`C` CPU, `M` memory, `S` swap, `U` disk, `I` iowait,
`P` GPU, `B` battery, `F` fan) fill by percentage. For non-percentage
columns the gauge maps the lmon state to a rough level; use `style=text` if
you need an exact numeric value for those in the bar.

### Popup

The popup is a compact system pulse, not a wall of cards. Its layout follows
related signals:

- **CPU** — usage, temperature, load and the last-30-sample CPU usage
  histogram share one block. When CPU is over a threshold, this block becomes
  the large attention card: a thermometer when the sensor exists, one big
  value, the limit sentence, CPU usage fill, `CPU waiting on input/output`,
  load and a per-sample histogram on a single 0–100% axis. Temperature stays
  a current value and thermometer; it is not a second line on the CPU axis.
  The calm and alert cards share one fixed 230-unit CPU slot, so their different content never moves the sections below.
- **Memory & storage** — `RAM`, `Swap` (`on disk`) and `Disk` (`root volume`)
  in one row, without causal arrows: swap is not always the same disk as the
  root volume.
- **Network checks** — `You → Gateway → Internet`; the bare millisecond values
  sit above the arrows (`0 ms`, `67 ms`) and are the RTT to the node on the
  right, not a per-hop increment. Below is the shared ping histogram: wide
  Internet bars, narrow Gateway bars, on one ms axis with 150 / 300 ms limits
  shown directly on the axis.
- **Other** — any non-default columns you add (`GPU`, `Battery`, `Fan`, disk
  latency, queues, RX/TX, …) appear in a compact secondary list.

A persistent summary card sits at the top and always keeps the same height.
In the normal state it says **All clear** with the normal/N/A counts; if
something is wrong it names the culprit, for example `CPU temperature is high`
or `CPU usage is high`, gives the threshold sentence and its value. When
several indicators are out of range the rest are counted (`+N more`). Because
the card is always present, the sections below never jump between calm and
alert states.

Each metric's state is shown by **colour and a shape** (● ok, ◆ warning,
▲ critical, ○ no data) plus its **fill**. The old `OK` / `WARN` / `ALERT`
text badges are gone; the state is not carried by colour alone. Normal state
is deliberately muted: the popup should be quiet until a threshold is
crossed.

A short **`lmon →`** button launches the full TUI; Enter also launches it,
Escape closes. Both do nothing until setup has verified the helper. The popup uses the standard `KeyboardPanel`, `Style.font`,
`Style.cornerRadius` and spacing tokens from Omarchy.

### Thresholds and labels

Limit text and chart bands follow lmon 1.57.4's three-level defaults.
The JSON state is the source of truth: with the default `green/yellow/red`
marks, `warning` starts above yellow and `critical` at red. For example,
NET is `50 / 150 / 300 ms` — the warning threshold is 150 ms and the critical
one is 300 ms — CPU is `50 / 80 / 100`, temperature `60 / 75 / 90`, disk
`80 / 90 / 100`, swap `30 / 70 / 100`, iowait `5 / 20 / 50`, gateway
`10 / 50 / 100`. The ping histogram expands its scale when a value exceeds the
critical mark (e.g. 803 ms on a 950 ms scale) and always shows its limits.

### History

The BarWidget keeps a shared **30-slot** timeline for the configured popup
columns; the charts draw CPU usage (`C`), gateway (`G`) and internet (`N`).
History is local and in-memory only and starts again when the shell restarts.
**Each bar is one observation cycle** — no line between samples and no invented
values in between. Every cycle appends one entry for every configured column,
including a `null` gap for `no_reply`, `no_sensor`, `blank`, or a column absent
from the response. Gaps are left empty and are never shifted out of the shared
time grid; old values cannot look fresh while another row keeps updating. The
caption shows how many cycles are available (`last 18 samples`, `last 18 pings`),
so a short history is never presented as a full one. The chart always reserves
**30 slots** and fills them from the right as samples arrive, so the bar width
does not change with history length. Each bar is coloured by the state saved
with that sample: one high ping makes one warning/critical bar, not the whole
history. Temperature is a current value, not a second historical scale.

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

## Tests

```sh
node --test tests/test-history.mjs tests/test-wiring.mjs
LMON_TEST_TARBALL=/path/to/lmon_linux_amd64.tar.gz bash tests/test-installer.sh
```

`test-history` covers null gaps and the shared 30-slot timeline; `test-wiring` guards the setup /
dispatcher / Retry wiring, the persistent summary card, the fixed 230-unit CPU slot (both cards
anchored to the same rectangle), the fixed 56-unit memory row and the reduced type/padding tokens. The installer test needs Linux and runs two concurrent first installs
against one shared `XDG_DATA_HOME`, plus a slow-download timeout case with no orphan. Set
`LMON_TEST_TARBALL` to an official archive for an offline run; otherwise it downloads the pinned
release. Both scripts use temporary directories and do not touch the real helper.

### Fast mock UI stand

For layout work there is no need to run lmon or load the CPU. Temporarily
replace only `<installed-plugin>/bin/lmon` with `tests/mock-lmon.sh` (the real
helper in `XDG_DATA_HOME` is untouched), then switch states at the next poll:

```sh
echo calm         > /tmp/lmon-mock-state
echo cpu-warning  > /tmp/lmon-mock-state
echo cpu-critical > /tmp/lmon-mock-state
echo net-warning  > /tmp/lmon-mock-state
```

`mock-lmon.sh` emits the same `{time, exit_code, columns[]}` JSON shape as the
real helper. Restore the original `bin/lmon` afterwards. Use the mock stand
for quick visual/geometry checks; final verification still uses real lmon.

Layout regression is checked in the VM geometry log as well:
`contentColumn 348×636, implicitHeight 636` in both calm and CPU alert; direct-child y values
match in both states (header 0, summary 27, CPU slot 88/h230, memory title 328/cards 348,
network 414/434/507/584, footer 608). The audit brief and GPT verdict are in
`docs/layout-audit-v1.7.2.md`. Screenshot tests stay a secondary check, not the only gate.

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
