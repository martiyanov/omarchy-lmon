import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const read = name => fs.readFileSync(new URL(`../${name}`, import.meta.url), "utf8");

test("the dispatcher never installs and returns 127 when the helper is absent", () => {
  const bin = read("bin/lmon");
  assert.ok(!bin.includes("install-lmon"), "bin/lmon must not call the installer");
  assert.match(bin, /exit 127/);
  assert.match(bin, /exec "\$BIN"/);
});

test("polling is gated by helperReady and setup is a separate bounded process", () => {
  const qml = read("BarWidget.qml");
  assert.match(qml, /running: root\.helperReady/);
  assert.match(qml, /command: \["\/usr\/bin\/timeout", "--kill-after=5", "180", "\/bin\/sh", root\.lmonInstaller\]/);
  assert.match(qml, /Component\.onCompleted: root\.startSetup\(\)/);
  assert.match(qml, /function retrySetup\(\)/);
});

test("missingBinary changes are synced into the panel (Retry after error)", () => {
  const qml = read("BarWidget.qml");
  assert.match(qml, /onMissingBinaryChanged: syncPanel\(\)/);
  const panel = read("Panel.qml");
  assert.match(panel, /hostWidget\.retrySetup\(\)/);
  assert.match(panel, /Retry →/);
});

test("the TUI is never launched until setup has verified the helper", () => {
  const qml = read("BarWidget.qml");
  assert.match(qml, /if \(missing === true\) root\.helperReady = false/);
  assert.match(qml, /if \(exitCode === 127\) root\.fail/);
  const panel = read("Panel.qml");
  assert.match(panel, /root\.hostWidget\.helperReady !== true/);
});

test("the summary card is persistent/fixed-height and CPU tick optics are guarded", () => {
  const qml = read("Panel.qml");
  assert.match(qml, /id: summaryCard/);
  assert.match(qml, /Layout\.preferredHeight: Style\.space\(56\)/);
  assert.ok(!qml.includes("genericAlertRow"), "the old conditional alert block must be gone");
  assert.match(qml, /var axisLeft = Style\.space\(36\)/);
});

test("compact padding and the one-to-two-point type reduction are present", () => {
  const qml = read("Panel.qml");
  assert.match(qml, /panelPad: Math\.round\(Style\.spacing\.popupPadding \/ 2\)/);
  assert.match(qml, /uiFontHeading: Math\.max\(8, Style\.font\.heading - 2\)/);
  assert.match(qml, /uiFontBody: Math\.max\(8, Style\.font\.body - 1\)/);
  assert.ok(!/LMON-GEOM\d/.test(qml));
});

test("layout uses one fixed CPU slot so calm and alert keep the same height", () => {
  const qml = read("Panel.qml");
  assert.match(qml, /id: cpuSlot/);
  assert.match(qml, /id: cpuSlot[\s\S]{0,500}Layout\.minimumHeight: Style\.space\(230\)[\s\S]{0,200}Layout\.preferredHeight: Style\.space\(230\)[\s\S]{0,200}Layout\.maximumHeight: Style\.space\(230\)/);
  assert.match(qml, /id: cpuAlertCard[\s\S]{0,500}anchors\.fill: parent/);
  assert.match(qml, /id: cpuCalmCard[\s\S]{0,500}anchors\.fill: parent/);
  assert.match(qml, /spacing: Style\.space\(2\)\n\s+Layout\.fillHeight: false\n\s+Layout\.minimumHeight: Style\.space\(56\)\n\s+Layout\.preferredHeight: Style\.space\(56\)\n\s+Layout\.maximumHeight: Style\.space\(56\)/);
  assert.ok(!/id: cpu(?:Alert|Calm)Card[\s\S]{0,300}Layout\.fillHeight: true/.test(qml));
});

test("mock lmon stand emits the real JSON shape for every state", () => {
  const tmp = `${os.tmpdir()}/lmon-mock-test-${process.pid}`;
  const script = fileURLToPath(new URL("../tests/mock-lmon.sh", import.meta.url));
  try {
    for (const [mode, state] of [["calm", "ok"], ["cpu-warning", "warning"], ["cpu-critical", "critical"], ["net-critical", "critical"]]) {
      fs.writeFileSync(tmp, mode + "\n");
      const raw = execFileSync("sh", [script], { env: { ...process.env, LMON_MOCK_STATE_FILE: tmp }, encoding: "utf8" });
      const payload = JSON.parse(raw);
      assert.equal(payload.exit_code, 0);
      assert.ok(Array.isArray(payload.columns) && payload.columns.length === 9);
      const id = mode.startsWith("cpu") ? "C" : "N";
      assert.equal(payload.columns.find(c => c.id === id).state, state);
    }
  } finally { try { fs.unlinkSync(tmp); } catch {} }
});

test("contentColumn margins are equal for any panel padding (no hard-coded width drift)", () => {
  const qml = read("Panel.qml");
  assert.match(qml, /property int contentWidth: 0/);
  assert.ok(!qml.includes("root.panelWidth - root.panelPad * 4"), "old fixed width formula must be gone");
  assert.match(qml, /contentColumn[\s\S]{0,500}width: parent\.width - root\.panelPad \* 2/);
  assert.match(qml, /onWidthChanged: root\.contentWidth = Math\.round\(width\)/);
  assert.match(qml, /KeyboardPanel \{[\s\S]{0,1000}padding: Math\.max\(4, root\.panelPad - 2\)/);
  assert.match(qml, /networkLinkWidth: Math\.max\(0, Math\.floor\(\(root\.contentWidth - 3 \* Style\.space\(64\) - 4 \* Style\.space\(4\)\) \/ 2\)\)/);
});
