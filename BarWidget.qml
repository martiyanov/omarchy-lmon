import QtQuick
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons

BarWidget {
  id: root
  moduleName: "io.github.martiyanov.lmon"

  property var payload: null
  property string lastError: ""
  property double lastUpdate: 0
  property bool missingBinary: false
  property string focusId: ""
  property var history: ({})

  readonly property string barItems: String(setting("items", "CMNTU"))
  readonly property string panelCols: String(setting("cols", "NGCLMITUS"))
  readonly property string barStyle: String(setting("style", "blocks")).toLowerCase() === "text" ? "text" : "blocks"
  readonly property int pollMs: Math.max(1000, Number(setting("interval", 5)) * 1000)
  readonly property int historyLimit: 30
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property string lmonHelper: decodeURIComponent(String(Qt.resolvedUrl("bin/lmon")).replace(/^file:\/\//, ""))

  // The bar can be transparent over any wallpaper, so use the contrast color
  // the bar computed for that background (not the theme-only foreground).
  // That makes the state palette adapt to light and dark surroundings.
  readonly property color contrastColor: root.bar && root.bar.barForeground && root.bar.barForeground.a > 0.05
    ? root.bar.barForeground
    : (root.bar && root.bar.foreground ? root.bar.foreground : Commons.Color.foreground)
  readonly property bool lightSurface: root.luminanceOf(root.contrastColor) < 0.5
  readonly property color okColor: root.lightSurface ? "#00462f" : "#55e08b"
  readonly property color warnColor: root.lightSurface ? "#673900" : "#ffc857"
  readonly property color critColor: root.lightSurface ? "#861227" : "#ff5c73"
  readonly property color idleColor: root.lightSurface ? "#40535a" : "#93a1aa"

  function luminanceOf(c) {
    if (!c) return 0.5
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
  }

  readonly property int segmentCount: 5
  readonly property int gaugeWidth: Math.max(5, Math.round(root.barSize * 0.27))
  readonly property real gaugeHeight: Math.max(root.segmentCount, root.barSize - Style.space(8))
  readonly property int gaugeGap: Math.max(2, Style.space(4))
  readonly property int segmentGap: Math.max(1, Style.space(1))
  readonly property real segmentHeight: (root.gaugeHeight - (root.segmentCount - 1) * root.segmentGap) / root.segmentCount

  readonly property var percentIds: ({ C: true, M: true, S: true, U: true, I: true, P: true, B: true, F: true })

  readonly property string queryCols: {
    var seen = ({})
    var out = []
    var all = tokens(root.panelCols).concat(tokens(root.barItems))
    for (var i = 0; i < all.length; i++) {
      var key = String(all[i]).toUpperCase()
      if (!seen[key]) {
        seen[key] = true
        out.push(all[i])
      }
    }
    return out.join(",")
  }

  readonly property var dataCols: payload && Array.isArray(payload.columns) ? payload.columns : []

  readonly property var barRows: {
    var ids = tokens(root.barItems)
    if (ids.length === 0) ids = ["C", "M", "N", "T", "U"]
    var out = []
    for (var i = 0; i < ids.length; i++) {
      var c = columnFor(ids[i])
      if (c) out.push(c)
      else out.push({ id: ids[i], head: ids[i], value: null, state: "blank", missing: true })
    }
    return out
  }

  // One short label in the bar helps a new user identify the culprit without
  // remembering the five-column order. Its width is reserved in every state,
  // so the bar never shifts when a warning appears.
  readonly property int alertLabelWidth: Style.space(30)
  readonly property var barAlertRow: {
    // Mirror Panel.primaryIssue: by severity, then by the popup column order.
    // Otherwise the bar could label CPU while the popup names Internet.
    var best = null
    var bestRank = 0
    var ids = tokens(root.panelCols)
    for (var i = 0; i < ids.length; i++) {
      var row = columnFor(ids[i])
      if (!row) continue
      var state = String(row.state || "blank")
      var rank = state === "critical" || state === "no_reply" ? 3
        : (state === "warning" ? 2 : 0)
      if (rank > bestRank) {
        bestRank = rank
        best = row
      }
    }
    if (best) return best
    for (var j = 0; j < root.barRows.length; j++) {
      var s2 = String(root.barRows[j].state || "blank")
      var r2 = s2 === "critical" || s2 === "no_reply" ? 3 : (s2 === "warning" ? 2 : 0)
      if (r2 > bestRank) { bestRank = r2; best = root.barRows[j] }
    }
    return best
  }
  readonly property string barAlertLabel: root.barAlertRow
    ? String(root.barAlertRow.head || root.barAlertRow.id || "").toUpperCase()
    : ""
  readonly property color barAlertColor: root.barAlertRow
    ? root.stateColor(String(root.barAlertRow.state || "blank"))
    : root.contrastColor

  function shellQuote(value) {
    return "'" + String(value).replace(/'/g, "'\\''") + "'"
  }

  function tokens(raw) {
    var parts = String(raw || "").toUpperCase().replace(/[^A-Z0-9]+/g, "")
    var out = []
    for (var i = 0; i < parts.length; i++) out.push(parts.charAt(i))
    return out
  }

  function columnFor(id) {
    for (var i = 0; i < root.dataCols.length; i++) {
      if (String(root.dataCols[i].id).toUpperCase() === String(id).toUpperCase()) return root.dataCols[i]
    }
    return null
  }

  function isPercent(id) {
    return root.percentIds[String(id).toUpperCase()] === true
  }

  function valueText(col) {
    if (!col) return "·"
    var state = String(col.state || "blank")
    if (state === "no_reply") return "..."
    if (state === "no_sensor" || state === "blank") return "·"
    if (col.value === null || col.value === undefined) return "·"
    var s = String(col.value)
    if (isPercent(col.id)) return s + "%"
    var id = String(col.id).toUpperCase()
    if (id === "N" || id === "G" || id === "A") return s + "ms"
    return s
  }

  function itemText(col) {
    var head = String(col.head || col.id)
    if (root.lastError !== "" || !root.payload) return head + " ·"
    return head + " " + valueText(col)
  }

  function gaugeFraction(col) {
    if (!col || root.lastError !== "") return 0
    var state = String(col.state || "blank")
    if (state === "no_sensor" || state === "blank") return 0
    if (state === "no_reply") return 1
    if (isPercent(col.id)) {
      if (col.value === null || col.value === undefined) return 0
      return Math.max(0, Math.min(1, Number(col.value) / 100))
    }
    if (state === "critical") return 1
    if (state === "warning") return 0.66
    return 0.33
  }

  function gaugeFilled(col) {
    return Math.max(0, Math.min(root.segmentCount, Math.round(gaugeFraction(col) * root.segmentCount)))
  }

  function stateColor(state) {
    if (state === "critical" || state === "no_reply") return root.critColor
    if (state === "warning") return root.warnColor
    if (state === "no_sensor" || state === "blank") return root.idleColor
    return root.okColor
  }

  function gaugeColor(col) {
    if (root.lastError !== "") return root.critColor
    if (!col) return root.idleColor
    return stateColor(String(col.state || "blank"))
  }

  function gaugeTrack(col) {
    var c = root.lastError !== "" ? root.critColor : root.contrastColor
    return Qt.rgba(c.r, c.g, c.b, root.lastError !== "" ? 0.30 : 0.18)
  }

  function itemColor(col) {
    if (root.lastError !== "") return stateColor("critical")
    if (!col) return stateColor("blank")
    return stateColor(String(col.state || "blank"))
  }

  function itemTooltip(col) {
    if (root.missingBinary) return "lmon helper is unavailable — click for details"
    if (root.lastError !== "") return "lmon: " + root.lastError + " — click for details"
    if (!root.payload) return "lmon: waiting for first sample"
    var head = String(col.head || col.id)
    if (col.value === null || col.value === undefined) {
      return head + ": " + (String(col.state) === "no_sensor" ? "no sensor" : "no reply") + " — click for details"
    }
    return head + ": " + valueText(col) + " (" + String(col.state || "blank") + ") — click for details"
  }

  function groupTooltip() {
    if (root.missingBinary) return "lmon helper is unavailable — click for details"
    if (root.lastError !== "") return "lmon: " + root.lastError
    if (!root.payload) return "lmon: waiting for first sample"
    var parts = []
    for (var i = 0; i < root.barRows.length; i++) {
      var col = root.barRows[i]
      var head = String(col.head || col.id || "")
      if (col.missing === true) { parts.push(head + ": —"); continue }
      if (col.value === null || col.value === undefined) {
        parts.push(head + ": " + (String(col.state) === "no_sensor" ? "no sensor" : "no reply"))
      } else {
        parts.push(head + ": " + valueText(col) + " (" + String(col.state || "blank") + ")")
      }
    }
    return parts.join(" · ") + " — click for details"
  }

  function groupText() {
    var parts = []
    for (var i = 0; i < root.barRows.length; i++) parts.push(itemText(root.barRows[i]))
    return parts.join("  ")
  }

  function groupColor() {
    if (root.lastError !== "") return stateColor("critical")
    var warning = false
    for (var i = 0; i < root.barRows.length; i++) {
      var state = String(root.barRows[i].state || "blank")
      if (state === "critical" || state === "no_reply") return stateColor("critical")
      if (state === "warning") warning = true
    }
    return stateColor(warning ? "warning" : "ok")
  }

  function refresh() {
    if (probe.running) return
    probe.running = true
  }

  function fail(message, missing) {
    root.payload = null
    root.lastError = message
    root.missingBinary = missing === true
    root.lastUpdate = 0
  }

  function apply(raw) {
    try {
      var data = JSON.parse(String(raw || "").trim())
      if (!data || !Array.isArray(data.columns)) throw new Error("unexpected JSON")
      root.payload = data
      root.lastError = ""
      root.missingBinary = false
      root.lastUpdate = Date.now()
      var prev = root.history || ({})
      var next = ({})
      var wanted = tokens(root.panelCols)
      for (var i = 0; i < data.columns.length; i++) {
        var col = data.columns[i]
        var id = String(col.id || "").toUpperCase()
        if (id.length === 0) continue
        // The payload is the union of bar items and popup columns. Only
        // popup columns need history; otherwise an excluded NET column would
        // keep drawing an old internet series.
        if (wanted.indexOf(id) < 0) continue
        var samples = prev[id] ? prev[id].slice(0) : []
        var state = String(col.state || "blank")
        if (state !== "no_sensor" && state !== "blank" && state !== "no_reply"
            && col.value !== null && col.value !== undefined && isFinite(Number(col.value))) {
          samples.push({ v: Number(col.value), s: state })
          if (samples.length > root.historyLimit) samples.shift()
        }
        next[id] = samples
      }
      root.history = next
    } catch (e) {
      root.fail("invalid JSON from lmon")
    }
  }

  function pruneHistory() {
    var wanted = tokens(root.panelCols)
    var prev = root.history || ({})
    var next = ({})
    for (var id in prev) {
      if (wanted.indexOf(String(id).toUpperCase()) >= 0) next[id] = prev[id]
    }
    root.history = next
  }

  function togglePanel(id) {
    root.focusId = (id === undefined || id === null) ? "" : String(id).toUpperCase()
    if (panelLoader.item) panelLoader.item.toggle()
  }

  function open() {
    if (panelLoader.item) panelLoader.item.open("{}")
  }

  function close() {
    if (panelLoader.item) panelLoader.item.close()
  }

  function syncPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("payload" in target) target.payload = root.payload
    if ("error" in target) target.error = root.lastError
    if ("missingBinary" in target) target.missingBinary = root.missingBinary
    if ("lmonHelper" in target) target.lmonHelper = root.lmonHelper
    if ("focusId" in target) target.focusId = root.focusId
    if ("columns" in target) target.columns = root.panelCols
    if ("history" in target) target.history = root.history
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("anchorItem" in target) target.anchorItem = root
    if ("hostWidget" in target) target.hostWidget = root
    syncPanel()
  }

  onBarChanged: injectPanel()
  onPayloadChanged: syncPanel()
  onLastErrorChanged: syncPanel()
  onFocusIdChanged: syncPanel()
  onPanelColsChanged: {
    root.pruneHistory()
    root.syncPanel()
  }
  onHistoryChanged: syncPanel()

  Timer {
    interval: root.pollMs
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Timer {
    id: probeTimeout
    interval: Math.max(5000, root.pollMs * 2)
    running: probe.running
    onTriggered: {
      if (probe.running) {
        probe.running = false
        root.fail("lmon did not answer in time")
      }
    }
  }

  Process {
    id: probe
    // Quickshell does not emit exited when the binary itself cannot be
    // launched. Starting through sh gives us exitCode 127 for a missing lmon.
    command: ["/bin/sh", "-c", "exec " + shellQuote(root.lmonHelper) + " --once --json --no-hints --cols " + shellQuote(root.queryCols)]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.apply(String(text || ""))
    }
    onExited: function(exitCode) {
      // lmon may exit non-zero for warning/critical states; a valid JSON body
      // is still a successful reading. Only fail when no payload was parsed.
      if (exitCode === 127 && root.payload === null) root.fail("bundled lmon helper is unavailable", true)
      else if (exitCode !== 0 && root.payload === null) root.fail("lmon exited with " + String(exitCode))
    }
  }

  Loader {
    id: barContent
    active: true
    sourceComponent: root.barStyle === "blocks" ? gaugeRow : textRow
  }

  Component {
    id: gaugeRow

    WidgetButton {
      id: gaugeGroup
      bar: root.bar
      text: ""
      hasVisualContent: true
      keepSpace: true
      fixedWidth: Math.max(1, root.alertLabelWidth + root.gaugeGap
        + root.barRows.length * root.gaugeWidth + Math.max(0, root.barRows.length - 1) * root.gaugeGap)
      fixedHeight: root.barSize
      tooltipText: root.groupTooltip()
      onPressed: function(button) {
        if (button === Qt.LeftButton) root.togglePanel()
      }

      Row {
        anchors.centerIn: parent
        spacing: root.gaugeGap

        Text {
          width: root.alertLabelWidth
          height: root.barSize
          text: root.barAlertLabel
          color: root.barAlertColor
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          horizontalAlignment: Text.AlignRight
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideLeft
        }

        Repeater {
          model: root.barRows
          delegate: Item {
            id: gauge
            required property var modelData
            readonly property int filled: root.gaugeFilled(modelData)

            width: root.gaugeWidth
            height: root.barSize

            Item {
              anchors.centerIn: parent
              z: -1
              width: root.gaugeWidth
              height: root.gaugeHeight

              Column {
                anchors.fill: parent
                spacing: root.segmentGap

                Repeater {
                  model: root.segmentCount
                  delegate: Rectangle {
                    width: parent.width
                    height: root.segmentHeight
                    radius: Math.min(root.segmentHeight / 2, 1.5)
                    color: index >= root.segmentCount - gauge.filled
                      ? root.gaugeColor(gauge.modelData)
                      : root.gaugeTrack(gauge.modelData)
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  Component {
    id: textRow

    WidgetButton {
      id: textGroup
      bar: root.bar
      text: root.groupText()
      foreground: root.groupColor()
      fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      horizontalMargin: 3
      tooltipText: root.groupTooltip()
      onPressed: function(button) {
        if (button === Qt.LeftButton) root.togglePanel()
      }
    }
  }

  implicitWidth: barContent.item ? Math.max(1, barContent.item.childrenRect.width) : 1
  implicitHeight: barContent.item ? Math.max(1, barContent.item.childrenRect.height) : 1

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }
}
