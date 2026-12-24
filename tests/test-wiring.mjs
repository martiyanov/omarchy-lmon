import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";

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
