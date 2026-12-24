import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  property var bar: null
  property var anchorItem: null
  property var hostWidget: null
  property var manifest: null
  property bool opened: false
  property var payload: null
  property string error: ""
  property bool missingBinary: false
  property string lmonHelper: "lmon"
  property string columns: "NGCLMITUS"
  property string focusId: ""
  property var history: ({})

  readonly property int panelWidth: Style.space(376)
  readonly property int panelPad: Style.spacing.popupPadding
  // Leave a small right inset in addition to the panel padding. On the
  // 1074-px-wide Try Omarchy monitor the old 348-px column ran right up to
  // the card border, making the last character look clipped.
  readonly property int contentWidth: root.panelWidth - root.panelPad * 2 - Style.space(6)
  // The popup height is deliberately stable: warning cards come and go,
  // the window must not jump. The CPU chart is the flexible row and fills
  // whatever is left when the alert is absent.
  readonly property int panelHeight: Style.space(650)

  readonly property var percentIds: ({ C: true, M: true, S: true, U: true, I: true, P: true, B: true, F: true, K: true, E: true })

  // Default lmon thresholds. They are only used for caption/limit labels;
  // the actual health state (colour) always comes from lmon's JSON.
  // lmon 1.57.4 has three marks: green / yellow / red. JSON "warning"
  // starts above yellow, "critical" at red (main.go defaults).
  readonly property var thresholdMap: ({
    N: [50, 150, 300], G: [10, 50, 100], C: [50, 80, 100], T: [60, 75, 90],
    M: [60, 85, 97], U: [80, 90, 100], S: [30, 70, 100], I: [5, 20, 50],
    K: [60, 85, 100], P: [50, 85, 100], H: [60, 80, 90], F: [60, 85, 100],
    A: [10, 50, 100], B: [50, 20, 0]
  })

  readonly property bool lightSurface: luminanceOf(Commons.Color.popups.background) > 0.5
  readonly property color okColor: root.lightSurface ? "#00462f" : "#55e08b"
  readonly property color warnColor: root.lightSurface ? "#673900" : "#ffc857"
  readonly property color critColor: root.lightSurface ? "#861227" : "#ff5c73"
  readonly property color idleColor: root.lightSurface ? "#40535a" : "#93a1aa"
  readonly property color quietOkColor: root.lightSurface ? "#3c6553" : "#7c9d8b"
  readonly property color stateInk: root.lightSurface ? "#f5fbf7" : "#08110c"
  readonly property color mutedText: root.tint(Commons.Color.popups.text, 0.70)
  readonly property color faintText: root.tint(Commons.Color.popups.text, 0.58)

  function luminanceOf(c) {
    if (!c) return 0.5
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
  }

  // ---------------------------------------------------------------------
  // Data helpers
  // ---------------------------------------------------------------------

  readonly property var rows: {
    var p = root.payload
    if (!p || !Array.isArray(p.columns)) return []
    var ids = tokens(root.columns)
    if (ids.length === 0) return p.columns
    var out = []
    for (var i = 0; i < ids.length; i++) {
      for (var j = 0; j < p.columns.length; j++) {
        if (String(p.columns[j].id).toUpperCase() === String(ids[i]).toUpperCase()) {
          out.push(p.columns[j])
          break
        }
      }
    }
    return out
  }

  readonly property var rowById: {
    var out = ({})
    for (var i = 0; i < root.rows.length; i++) {
      var id = String(root.rows[i].id || "").toUpperCase()
      if (id.length > 0) out[id] = root.rows[i]
    }
    return out
  }

  readonly property var cpuCol: root.rowById["C"] || null
  readonly property var tempCol: root.rowById["T"] || null
  readonly property var loadCol: root.rowById["L"] || null
  readonly property var iowaitCol: root.rowById["I"] || null
  readonly property var memCol: root.rowById["M"] || null
  readonly property var swapCol: root.rowById["S"] || null
  readonly property var diskCol: root.rowById["U"] || null
  readonly property var netCol: root.rowById["N"] || null
  readonly property var gatewayCol: root.rowById["G"] || null

  function tokens(raw) {
    var parts = String(raw || "").toUpperCase().replace(/[^A-Z0-9]+/g, "")
    var out = []
    for (var i = 0; i < parts.length; i++) out.push(parts.charAt(i))
    return out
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
    if (id === "T" || id === "H") return s + "°"
    return s
  }

  function labelText(col) {
    var id = String(col.id || "").toUpperCase()
    if (id === "N") return "Internet"
    if (id === "G") return "Gateway"
    if (id === "C") return "CPU"
    if (id === "L") return "Load"
    if (id === "M") return "Memory"
    if (id === "T") return "CPU temp"
    if (id === "U") return "Disk"
    if (id === "S") return "Swap"
    if (id === "I") return "I/O wait"
    if (id === "P") return "GPU"
    if (id === "B") return "Battery"
    if (id === "F") return "Fan"
    if (id === "H") return "GPU temp"
    if (id === "A") return "Disk latency"
    if (id === "K") return "Disk busy"
    if (id === "Q") return "Disk queue"
    if (id === "R") return "RX"
    if (id === "J") return "TX"
    if (id === "E") return "Net err"
    if (id === "W") return "GPU power"
    if (id === "V") return "NVMe temp"
    if (id === "Z") return "Memory pressure"
    if (id === "O") return "Failed units"
    if (id === "X") return "Reboot needed"
    if (id === "PW") return "CPU power"
    if (id === "WR") return "NVMe wear"
    return String(col.head || col.id || "metric")
  }

  function readableName(col) {
    if (!col) return ""
    var id = String(col.id || "").toUpperCase()
    if (id === "N") return "Internet latency"
    if (id === "G") return "Gateway latency"
    if (id === "C") return "CPU usage"
    if (id === "L") return "Load average"
    if (id === "M") return "Memory usage"
    if (id === "T") return "CPU temperature"
    if (id === "U") return "Disk usage"
    if (id === "S") return "Swap usage"
    if (id === "I") return "CPU I/O wait"
    if (id === "P") return "GPU usage"
    if (id === "H") return "GPU temperature"
    if (id === "B") return "Battery"
    return labelText(col)
  }

  function stateColor(state) {
    if (state === "critical" || state === "no_reply") return root.critColor
    if (state === "warning") return root.warnColor
    if (state === "no_sensor" || state === "blank") return root.idleColor
    return root.okColor
  }

  function quietStateColor(state) {
    if (state === "ok") return root.quietOkColor
    return root.stateColor(state)
  }

  function stateGlyph(state) {
    if (state === "critical" || state === "no_reply") return "▲"
    if (state === "warning") return "◆"
    if (state === "no_sensor" || state === "blank") return "○"
    return "●"
  }

  function severityRank(state) {
    if (state === "critical" || state === "no_reply") return 3
    if (state === "warning") return 2
    return 0
  }

  function gaugeFraction(col) {
    if (!col) return 0
    var state = String(col.state || "blank")
    if (state === "no_sensor" || state === "blank") return 0
    if (state === "no_reply") return 1
    if (isPercent(col.id)) {
      if (col.value === null || col.value === undefined) return 0
      return Math.max(0, Math.min(1, Number(col.value) / 100))
    }
    if (severityRank(state) >= 3) return 1
    if (severityRank(state) >= 2) return 0.66
    return 0.33
  }

  function thermoFraction(col) {
    if (!col || col.value === null || col.value === undefined) return 0
    return Math.max(0, Math.min(1, Number(col.value) / 75))
  }

  function numberWithUnit(value, id) {
    var s = String(value)
    var key = String(id || "").toUpperCase()
    if (key === "N" || key === "G" || key === "A") return s + " ms"
    if (key === "T" || key === "H") return s + "°"
    if (isPercent(key)) return s + "%"
    return s
  }

  function limitTextFor(col) {
    if (!col) return ""
    var pair = root.thresholdMap[String(col.id || "").toUpperCase()]
    if (!pair) return ""
    var state = String(col.state || "blank")
    var idx = state === "warning" ? 1 : (severityRank(state) >= 3 ? 2 : 0)
    return root.numberWithUnit(pair[idx], col.id)
  }

  function alertHeadline(col) {
    if (!col) return "All clear"
    var id = String(col.id || "").toUpperCase()
    var state = String(col.state || "blank")
    if (state === "no_reply") {
      if (id === "N") return "Internet is not responding"
      if (id === "G") return "Gateway is not responding"
      return root.readableName(col) + " has no reply"
    }
    if (id === "B") return "Battery is low"
    return root.readableName(col) + " is high"
  }

  function alertSentence(col) {
    if (!col) return ""
    if (String(col.state || "blank") === "no_reply") return "No reply from the probe."
    var lim = root.limitTextFor(col)
    if (lim !== "") {
      var grade = root.severityRank(String(col.state || "blank")) >= 3 ? "critical" : "warning"
      return "At or above the " + lim + " " + grade + " threshold."
    }
    return "Out of range."
  }

  function isPrimary(id) {
    return root.primaryIssue !== null
      && String(root.primaryIssue.id || "").toUpperCase() === String(id || "").toUpperCase()
  }

  // When a non-CPU metric is promoted to the alert card its number is shown
  // there once. Do not repeat it in the compact group (route / memory chain).
  function hideValueFor(id) {
    return root.genericAlertShown && root.isPrimary(id)
  }

  function tint(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, alpha)
  }

  // ---------------------------------------------------------------------
  // Summary
  // ---------------------------------------------------------------------

  readonly property int warningCount: {
    var n = 0
    for (var i = 0; i < root.rows.length; i++) {
      if (String(root.rows[i].state || "blank") === "warning") n++
    }
    return n
  }

  readonly property int criticalCount: {
    var n = 0
    for (var i = 0; i < root.rows.length; i++) {
      var s = String(root.rows[i].state || "blank")
      if (s === "critical" || s === "no_reply") n++
    }
    return n
  }

  readonly property int okCount: {
    var n = 0
    for (var i = 0; i < root.rows.length; i++) {
      if (String(root.rows[i].state || "blank") === "ok") n++
    }
    return n
  }

  readonly property int issueCount: root.warningCount + root.criticalCount

  readonly property var primaryIssue: {
    var best = null
    var bestRank = 0
    for (var i = 0; i < root.rows.length; i++) {
      var s = String(root.rows[i].state || "blank")
      var r = severityRank(s)
      if (r > bestRank) {
        bestRank = r
        best = root.rows[i]
      }
    }
    return best
  }

  readonly property color summaryColor: {
    if (!root.rows.length) return root.idleColor
    if (root.criticalCount > 0) return root.critColor
    if (root.warningCount > 0) return root.warnColor
    return root.quietOkColor
  }

  readonly property string summaryGlyph: {
    if (!root.rows.length) return "○"
    if (root.criticalCount > 0) return "▲"
    if (root.warningCount > 0) return "◆"
    return "●"
  }

  readonly property string summaryTitle: {
    if (!root.rows.length) return ""
    if (!root.primaryIssue) return "All clear"
    return root.alertHeadline(root.primaryIssue)
  }

  readonly property string summaryDetail: {
    if (!root.rows.length) return ""
    if (!root.primaryIssue) {
      var na = 0
      for (var i = 0; i < root.rows.length; i++) {
        var s = String(root.rows[i].state || "blank")
        if (s === "no_sensor" || s === "blank") na++
      }
      var text = root.okCount + " in normal range"
      if (na > 0) text += " · " + na + " N/A"
      return text
    }
    // The value and the limit are shown once, inside the alert card.
    // The header only names the culprit; do not repeat the same number here.
    var detail = ""
    if (root.issueCount > 1) detail = "+" + (root.issueCount - 1) + " more"
    return detail
  }

  // ---------------------------------------------------------------------
  // Group data
  // ---------------------------------------------------------------------

  function groupRows(ids) {
    var out = []
    for (var i = 0; i < root.rows.length; i++) {
      var id = String(root.rows[i].id || "").toUpperCase()
      if (ids.indexOf(id) >= 0) out.push(root.rows[i])
    }
    return out
  }

  function hasGroup(ids) {
    for (var i = 0; i < root.rows.length; i++) {
      if (ids.indexOf(String(root.rows[i].id || "").toUpperCase()) >= 0) return true
    }
    return false
  }

  function isCpuGroupId(id) {
    var s = String(id || "").toUpperCase()
    return s === "C" || s === "T" || s === "L" || s === "I"
  }

  readonly property bool hasCpuGroup: root.hasGroup(["C", "T", "L", "I"])
  readonly property bool hasStorageGroup: root.hasGroup(["M", "S", "U"])
  readonly property bool hasNetworkGroup: root.hasGroup(["N", "G"])

  readonly property bool cpuAlertShown: {
    if (!root.primaryIssue) return false
    return root.isCpuGroupId(root.primaryIssue.id)
  }

  readonly property bool genericAlertShown: root.issueCount > 0 && !root.cpuAlertShown

  readonly property var otherRows: {
    var skip = ["C", "T", "L", "I", "M", "S", "U", "N", "G"]
    var out = []
    for (var i = 0; i < root.rows.length; i++) {
      var id = String(root.rows[i].id || "").toUpperCase()
      if (skip.indexOf(id) < 0) out.push(root.rows[i])
    }
    return out
  }

  readonly property var cpuStatModel: {
    var out = []
    var ids = ["C", "T", "L"]
    var names = ["CPU", "temp", "load"]
    for (var i = 0; i < ids.length; i++) {
      if (ids[i] === "T" && !root.tempAvailable) continue
      var col = root.rowById[ids[i]]
      if (col) {
        out.push({
          label: names[i],
          value: root.valueText(col),
          color: root.quietStateColor(String(col.state || "blank"))
        })
      }
    }
    return out
  }

  readonly property var cpuFocusCol: root.cpuAlertShown ? root.primaryIssue : null
  readonly property color cpuAlertColor: root.cpuFocusCol ? root.stateColor(String(root.cpuFocusCol.state || "blank")) : root.warnColor
  readonly property string cpuFocusId: root.cpuFocusCol ? String(root.cpuFocusCol.id || "").toUpperCase() : ""
  readonly property bool tempAvailable: {
    var c = root.tempCol
    if (!c) return false
    var st = String(c.state || "blank")
    return st !== "no_sensor" && st !== "blank" && st !== "no_reply"
      && c.value !== null && c.value !== undefined
  }

  function cpuAlertKind() {
    return "CPU"
  }

  function cpuLegend() {
    if (root.cpuCol && root.tempAvailable) return "CPU usage · temperature"
    if (root.tempAvailable) return "temperature"
    if (root.cpuCol) return "CPU usage"
    return ""
  }

  function cpuAlertPhrase() {
    if (!root.cpuFocusCol) return ""
    var id = String(root.cpuFocusCol.id || "").toUpperCase()
    if (id === "T") return "CPU is getting hot"
    if (id === "C") return "CPU is working hard"
    if (id === "I") return "CPU is waiting on input/output"
    if (id === "L") return "CPU queue is long"
    return root.alertHeadline(root.cpuFocusCol)
  }

  // ---------------------------------------------------------------------
  // History charts (Canvas, drawn in logical pixels)
  // ---------------------------------------------------------------------

  function histFor(id) {
    var h = root.history ? root.history[String(id || "").toUpperCase()] : null
    return (h && h.length) ? h : []
  }

  function histCount(ids) {
    var n = 0
    for (var i = 0; i < ids.length; i++) {
      var h = root.histFor(ids[i])
      if (h.length > n) n = h.length
    }
    return n
  }

  function histCaption(ids, noun) {
    var n = root.histCount(ids)
    if (n < 2) return "history · collecting…"
    return "last " + n + " " + noun
  }

  function chartY(v, minV, maxV, h) {
    var pad = 6
    var f = (Number(v) - minV) / (maxV - minV)
    if (!isFinite(f)) f = 0
    f = Math.max(0, Math.min(1, f))
    return h - pad - f * (h - pad * 2)
  }

  function paintLine(ctx, samples, w, h, minV, maxV, color, lineWidth, dashed) {
    if (!samples || samples.length === 0) return
    var n = samples.length
    ctx.save()
    ctx.beginPath()
    ctx.lineWidth = lineWidth
    ctx.strokeStyle = color
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.setLineDash(dashed ? [2, 2] : [])
    for (var i = 0; i < n; i++) {
      var x = n === 1 ? w : i * w / (n - 1)
      var y = root.chartY(samples[i].v, minV, maxV, h)
      if (i === 0) ctx.moveTo(x, y)
      else ctx.lineTo(x, y)
    }
    ctx.stroke()
    ctx.setLineDash([])
    var lastX = n === 1 ? w : w
    var lastY = root.chartY(samples[n - 1].v, minV, maxV, h)
    ctx.beginPath()
    ctx.arc(lastX, lastY, lineWidth + 0.5, 0, Math.PI * 2)
    ctx.fillStyle = color
    ctx.fill()
    ctx.restore()
  }

  function paintCpuChart(ctx, w, h) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    var cS = root.histFor("C")
    var tS = root.histFor("T")
    var emphasize = root.cpuAlertShown
    var hasTemp = root.tempAvailable
    var axisInk = root.tint(Commons.Color.popups.text, 0.78)
    var gridInk = root.tint(Commons.Color.popups.text, 0.10)
    var axisLeft = Style.space(30)
    var axisRight = hasTemp ? Style.space(30) : 0
    var plotW = Math.max(10, w - axisLeft - axisRight)
    var axisFont = "600 " + Style.font.bodySmall + "px " + Style.font.family
    var tempTop = 100
    var tempBottom = 40
    var tempWarn = root.thresholdMap.T[1]
    var tempCrit = root.thresholdMap.T[2]
    var ty = root.chartY(tempWarn, tempBottom, tempTop, h)

    ctx.save()
    ctx.lineWidth = 1
    ctx.strokeStyle = gridInk
    for (var g = 0; g <= 100; g += 50) {
      var gy = root.chartY(g, 0, 100, h)
      ctx.beginPath()
      ctx.moveTo(axisLeft, gy)
      ctx.lineTo(axisLeft + plotW, gy)
      ctx.stroke()
    }
    ctx.restore()

    if (hasTemp) {
      ctx.save()
      ctx.beginPath()
      ctx.moveTo(axisLeft, ty)
      ctx.lineTo(axisLeft + plotW, ty)
      ctx.setLineDash([3, 3])
      ctx.lineWidth = 1
      ctx.strokeStyle = root.tint(root.warnColor, 0.55)
      ctx.stroke()
      ctx.strokeStyle = root.tint(root.critColor, 0.36)
      ctx.beginPath()
      ctx.moveTo(axisLeft, root.chartY(tempCrit, tempBottom, tempTop, h))
      ctx.lineTo(axisLeft + plotW, root.chartY(tempCrit, tempBottom, tempTop, h))
      ctx.stroke()
      ctx.restore()
    }

    var cState = root.cpuCol ? String(root.cpuCol.state || "blank") : "blank"
    var tState = root.tempCol ? String(root.tempCol.state || "blank") : "blank"
    var cColor = emphasize ? root.stateColor(cState) : root.quietStateColor(cState)
    var tColor = emphasize ? root.stateColor(tState) : root.quietStateColor(tState)

    ctx.save()
    ctx.translate(axisLeft, 0)
    root.paintLine(ctx, cS, plotW, h, 0, 100, cColor, 1.8, false)
    if (hasTemp) root.paintLine(ctx, tS, plotW, h, tempBottom, tempTop, tColor, 2.0, false)
    ctx.restore()

    // The scales are always visible: a line without its range is decoration.
    ctx.save()
    ctx.font = axisFont
    ctx.textBaseline = "middle"
    ctx.fillStyle = axisInk
    ctx.textAlign = "left"
    ctx.fillText("100%", 0, root.chartY(100, 0, 100, h))
    ctx.fillText("50", 0, root.chartY(50, 0, 100, h))
    ctx.fillText("0", 0, root.chartY(0, 0, 100, h))
    if (hasTemp) {
      ctx.textAlign = "right"
      ctx.fillText(tempTop + "°", w, root.chartY(tempTop, tempBottom, tempTop, h))
      ctx.fillStyle = root.tint(root.warnColor, 0.82)
      ctx.fillText(tempWarn + "°", w, ty)
      ctx.fillStyle = axisInk
      ctx.fillText(tempBottom + "°", w, root.chartY(tempBottom, tempBottom, tempTop, h))
    }
    ctx.restore()
  }

  function netScaleMax() {
    var peak = 0
    var top = root.netCritAt()
    var arrays = [root.histFor("N"), root.histFor("G")]
    for (var a = 0; a < arrays.length; a++) {
      for (var i = 0; i < arrays[a].length; i++) peak = Math.max(peak, Number(arrays[a][i].v))
    }
    if (peak > top) top = Math.ceil(peak * 1.08 / 50) * 50
    return top
  }

  function netWarnAt() { return root.netCol !== null ? root.thresholdMap.N[1] : root.thresholdMap.G[1] }
  function netCritAt() { return root.netCol !== null ? root.thresholdMap.N[2] : root.thresholdMap.G[2] }

  function paintNetChart(ctx, w, h) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    var nS = root.histFor("N")
    var gS = root.histFor("G")
    var span = Math.max(nS.length, gS.length)
    if (span === 0) return
    var axisLeft = Style.space(38)
    var plotW = Math.max(10, w - axisLeft)
    var axisFont = "600 " + Style.font.bodySmall + "px " + Style.font.family
    var scaleMax = root.netScaleMax()
    var warnAt = root.netWarnAt()
    var critAt = root.netCritAt()
    var axisInk = root.tint(Commons.Color.popups.text, 0.78)

    // Always keep the fixed warning/critical lines visible, also when a
    // high reading expands the axis above 150 ms.
    ctx.save()
    ctx.lineWidth = 1
    ctx.strokeStyle = root.tint(Commons.Color.popups.text, 0.10)
    var ticks = [0, warnAt, critAt, scaleMax]
    for (var g = 0; g < ticks.length; g++) {
      var gy = root.chartY(ticks[g], 0, scaleMax, h)
      ctx.beginPath()
      ctx.moveTo(axisLeft, gy)
      ctx.lineTo(w, gy)
      ctx.stroke()
    }
    ctx.restore()

    ctx.save()
    ctx.setLineDash([3, 3])
    ctx.lineWidth = 1
    ctx.strokeStyle = root.tint(root.warnColor, 0.55)
    ctx.beginPath()
    ctx.moveTo(axisLeft, root.chartY(warnAt, 0, scaleMax, h))
    ctx.lineTo(w, root.chartY(warnAt, 0, scaleMax, h))
    ctx.stroke()
    ctx.strokeStyle = root.tint(root.critColor, 0.42)
    ctx.beginPath()
    ctx.moveTo(axisLeft, root.chartY(critAt, 0, scaleMax, h))
    ctx.lineTo(w, root.chartY(critAt, 0, scaleMax, h))
    ctx.stroke()
    ctx.restore()

    ctx.save()
    ctx.font = axisFont
    ctx.textBaseline = "middle"
    ctx.textAlign = "right"
    ctx.fillStyle = root.tint(Commons.Color.popups.text, 0.64)
    ctx.fillText("limits " + warnAt + " / " + critAt + " ms", w, 6)
    ctx.textAlign = "left"
    ctx.fillStyle = axisInk
    // At a high scale the bottom ticks get closer than one line of text.
    // Keep the top value and the critical line; skip labels that would collide.
    var unique = []
    for (var t = 0; t < ticks.length; t++) {
      if (unique.indexOf(ticks[t]) < 0) unique.push(ticks[t])
    }
    unique.sort(function (a, b) { return b - a })
    var lastLabelY = -1000
    for (var u = 0; u < unique.length; u++) {
      var tick = unique[u]
      var tickY = root.chartY(tick, 0, scaleMax, h)
      if (lastLabelY > -500 && Math.abs(tickY - lastLabelY) < Style.font.bodySmall * 1.25) continue
      lastLabelY = tickY
      var label = String(tick) + (tick === scaleMax ? "ms" : "")
      ctx.fillText(label, 0, tickY)
    }
    ctx.restore()

    var nColor = root.quietStateColor(root.netCol ? String(root.netCol.state || "blank") : "blank")
    var gColor = root.quietStateColor(root.gatewayCol ? String(root.gatewayCol.state || "blank") : "blank")

    function drawSeries(samples, color, width, dashed) {
      if (samples.length === 0) return
      var offset = span - samples.length
      ctx.save()
      ctx.beginPath()
      ctx.lineWidth = width
      ctx.strokeStyle = color
      ctx.lineJoin = "round"
      ctx.lineCap = "round"
      ctx.setLineDash(dashed ? [2, 2] : [])
      for (var i = 0; i < samples.length; i++) {
        var x = span === 1 ? plotW : (i + offset) * plotW / (span - 1)
        var y = root.chartY(Number(samples[i].v), 0, scaleMax, h)
        if (i === 0) ctx.moveTo(x, y)
        else ctx.lineTo(x, y)
      }
      ctx.stroke()
      ctx.setLineDash([])
      ctx.restore()
    }

    ctx.save()
    ctx.translate(axisLeft, 0)
    drawSeries(gS, gColor, 1.4, true)
    drawSeries(nS, nColor, 1.8, false)
    ctx.restore()
  }

  function paintThermo(ctx, w, h, frac, color) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    var cx = w * 0.5
    var stemW = Math.max(7, w * 0.27)
    var stemTop = h * 0.06
    var bulbR = Math.min(w * 0.35, h * 0.235)
    var bulbCy = h - bulbR - 1
    var capR = stemW / 2

    function path() {
      ctx.beginPath()
      ctx.moveTo(cx - capR, stemTop + capR)
      ctx.quadraticCurveTo(cx - capR, stemTop, cx, stemTop)
      ctx.quadraticCurveTo(cx + capR, stemTop, cx + capR, stemTop + capR)
      ctx.lineTo(cx + capR, bulbCy - bulbR * 0.15)
      ctx.moveTo(cx + bulbR, bulbCy)
      ctx.arc(cx, bulbCy, bulbR, 0, Math.PI * 2)
      ctx.closePath()
    }

    ctx.save()
    path()
    ctx.clip()
    ctx.fillStyle = root.tint(Commons.Color.popups.text, 0.14)
    ctx.fillRect(0, 0, w, h)
    if (frac > 0) {
      ctx.fillStyle = color
      ctx.fillRect(0, h - frac * h, w, frac * h)
    }
    ctx.restore()

    ctx.save()
    path()
    ctx.lineWidth = Math.max(1.6, w * 0.04)
    ctx.strokeStyle = color
    ctx.stroke()
    ctx.restore()
  }

  function roundRectPath(ctx, x, y, w, h, r) {
    ctx.beginPath()
    ctx.moveTo(x + r, y)
    ctx.lineTo(x + w - r, y)
    ctx.quadraticCurveTo(x + w, y, x + w, y + r)
    ctx.lineTo(x + w, y + h - r)
    ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
    ctx.lineTo(x + r, y + h)
    ctx.quadraticCurveTo(x, y + h, x, y + h - r)
    ctx.lineTo(x, y + r)
    ctx.quadraticCurveTo(x, y, x + r, y)
    ctx.closePath()
  }

  function paintRouter(ctx, w, h, color) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    ctx.save()
    ctx.strokeStyle = color
    ctx.fillStyle = color
    ctx.lineWidth = 1.6
    ctx.lineCap = "round"
    ctx.beginPath()
    ctx.moveTo(w * 0.30, h * 0.45)
    ctx.lineTo(w * 0.25, h * 0.12)
    ctx.moveTo(w * 0.70, h * 0.45)
    ctx.lineTo(w * 0.75, h * 0.12)
    ctx.stroke()
    root.roundRectPath(ctx, w * 0.12, h * 0.45, w * 0.76, h * 0.32, h * 0.07)
    ctx.fill()
    ctx.fillStyle = Commons.Color.popups.background
    for (var i = 0; i < 3; i++) {
      ctx.beginPath()
      ctx.arc(w * (0.31 + i * 0.18), h * 0.61, Math.max(1, w * 0.04), 0, Math.PI * 2)
      ctx.fill()
    }
    ctx.restore()
  }

  function paintGlobe(ctx, w, h, color) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    var cx = w * 0.5
    var cy = h * 0.5
    var r = Math.min(w, h) * 0.40
    ctx.save()
    ctx.strokeStyle = color
    ctx.fillStyle = root.tint(color, 0.16)
    ctx.lineWidth = 1.5
    ctx.beginPath()
    ctx.arc(cx, cy, r, 0, Math.PI * 2)
    ctx.fill()
    ctx.stroke()
    ctx.beginPath()
    ctx.ellipse(cx, cy, r * 0.44, r, 0, 0, Math.PI * 2)
    ctx.stroke()
    ctx.beginPath()
    ctx.moveTo(cx - r, cy)
    ctx.lineTo(cx + r, cy)
    ctx.stroke()
    ctx.restore()
  }

  function paintLink(ctx, w, h, color) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    var y = h / 2
    ctx.save()
    ctx.strokeStyle = color
    ctx.lineWidth = 1
    ctx.beginPath()
    ctx.moveTo(0, y)
    ctx.lineTo(w - 5, y)
    ctx.stroke()
    ctx.beginPath()
    ctx.moveTo(w - 6, y - 3)
    ctx.lineTo(w, y)
    ctx.lineTo(w - 6, y + 3)
    ctx.closePath()
    ctx.fillStyle = color
    ctx.fill()
    ctx.restore()
  }

  function netLegend() {
    var out = []
    if (root.netCol !== null) out.push("solid internet")
    if (root.gatewayCol !== null) out.push("dashed gateway")
    return out.join(" · ")
  }

  function gatewayCaption() {
    if (!root.gatewayCol) return ""
    return root.hideValueFor("G") ? "GTW" : "GTW " + root.valueText(root.gatewayCol)
  }

  function networkCaption() {
    if (!root.netCol) return ""
    return root.hideValueFor("N") ? "NET" : "NET " + root.valueText(root.netCol)
  }

  function netSubtitle() {
    var out = []
    if (root.gatewayCol !== null) out.push("gateway")
    if (root.netCol !== null) out.push("internet")
    return out.length > 0 ? "ping: " + out.join(" → ") : ""
  }

  function sampledAt() {
    var raw = root.payload && root.payload.time
    if (!raw) return ""
    var d = new Date(String(raw))
    if (isNaN(d.getTime())) return ""
    return Qt.formatTime(d, "HH:mm")
  }

  function open(payloadJson) {
    root.opened = true
    if (root.hostWidget && typeof root.hostWidget.refresh === "function") root.hostWidget.refresh()
  }

  function close() {
    root.opened = false
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open("{}")
  }

  function dismiss() {
    root.close()
  }

  function openTerminal() {
    if (root.missingBinary) {
      Qt.openUrlExternally("https://github.com/martiyanov/lmon#install")
      root.close()
      return
    }
    Util.execArgv(["omarchy-launch-floating-terminal-with-presentation", root.lmonHelper || "lmon"])
    root.close()
  }

  // ---------------------------------------------------------------------
  // Popup
  // ---------------------------------------------------------------------

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    bar: root.bar
    owner: root.hostWidget || root
    open: root.opened
    contentWidth: popup.fittedContentWidth(root.panelWidth)
    contentHeight: popup.fittedContentHeight(root.panelHeight)
    margin: Style.space(12)
    focusTarget: popup.loadedContent

    content: Component {
      Item {
        id: body
        implicitWidth: root.panelWidth
        implicitHeight: root.panelHeight
        focus: true

        Keys.onEscapePressed: root.close()
        Keys.onReturnPressed: root.openTerminal()

        ColumnLayout {
          id: contentColumn
          x: root.panelPad
          y: root.panelPad
          width: root.contentWidth
          height: root.panelHeight - root.panelPad * 2
          spacing: Style.space(5)

          // --------------------------------------------------------- header
          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(19)
            spacing: Style.space(6)

            Rectangle {
              Layout.preferredWidth: Style.space(7)
              Layout.preferredHeight: Style.space(7)
              Layout.alignment: Qt.AlignVCenter
              radius: width / 2
              color: root.summaryColor
            }

            Text {
              text: "lmon"
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.heading
              font.bold: true
              font.letterSpacing: 0.5
              Layout.alignment: Qt.AlignVCenter
            }

            Text {
              text: "system pulse"
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.capitalization: Font.AllUppercase
              Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            Text {
              text: root.sampledAt()
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              Layout.alignment: Qt.AlignVCenter
            }

            Text {
              text: "×"
              color: root.tint(Commons.Color.popups.text, 0.64)
              font.family: Style.font.family
              font.pixelSize: Style.font.title
              Layout.alignment: Qt.AlignVCenter
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.close()
              }
            }
          }

          // -------------------------------------------------------- summary
          RowLayout {
            visible: root.rows.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(22)
            spacing: Style.space(6)

            Text {
              text: root.summaryGlyph
              color: root.summaryColor
              font.family: Style.font.family
              font.pixelSize: Style.font.title
              font.bold: true
              Layout.alignment: Qt.AlignVCenter
            }

            Text {
              text: root.summaryTitle
              color: root.summaryColor
              font.family: Style.font.family
              font.pixelSize: Style.font.heading
              font.bold: true
              elide: Text.ElideRight
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
            }

            Text {
              text: root.summaryDetail
              color: root.primaryIssue ? root.tint(root.summaryColor, 0.80) : root.mutedText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              Layout.alignment: Qt.AlignVCenter
              elide: Text.ElideRight
              Layout.maximumWidth: root.contentWidth * 0.55
            }
          }

          // --------------------------------------------- generic alert block
          Rectangle {
            visible: root.genericAlertShown
            Layout.fillWidth: true
            implicitHeight: genericAlertRow.implicitHeight + Style.space(14)
            radius: Style.space(10)
            color: root.tint(root.summaryColor, 0.08)
            border.width: 1
            border.color: root.tint(root.summaryColor, 0.50)

            RowLayout {
              id: genericAlertRow
              x: Style.space(10)
              y: Style.space(7)
              width: parent.width - Style.space(20)
              spacing: Style.space(10)

              Text {
                text: root.summaryGlyph
                color: root.summaryColor
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.space(1)


                Text {
                  text: root.primaryIssue ? root.alertSentence(root.primaryIssue) : ""
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                }
              }

              Text {
                text: root.primaryIssue ? root.valueText(root.primaryIssue) : ""
                color: root.summaryColor
                font.family: Style.font.family
                font.pixelSize: Style.font.display
                font.bold: true
                font.letterSpacing: -0.5
              }
            }
          }


          // --------------------------------------------------- CPU alert card
          Rectangle {
            id: cpuAlertCard
            visible: root.cpuAlertShown
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: cpuAlertColumn.implicitHeight + Style.space(15)
            radius: Style.space(10)
            color: root.tint(root.cpuAlertColor, 0.075)
            border.width: 1
            border.color: root.tint(root.cpuAlertColor, 0.56)

            ColumnLayout {
              id: cpuAlertColumn
              x: Style.space(10)
              y: Style.space(7)
              width: parent.width - Style.space(20)
              height: parent.height - Style.space(14)
              spacing: Style.space(3)

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(6)

                Text {
                  text: root.cpuAlertKind()
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  Layout.alignment: Qt.AlignBaseline
                }

                Item { Layout.fillWidth: true }

                Text {
                  text: root.cpuFocusCol ? root.valueText(root.cpuFocusCol) : "·"
                  color: root.cpuAlertColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.display
                  font.bold: true
                  font.letterSpacing: -0.5
                  Layout.alignment: Qt.AlignBaseline
                }
              }

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(10)

                Rectangle {
                  visible: root.tempAvailable
                  Layout.preferredWidth: Style.space(107)
                  Layout.preferredHeight: Style.space(95)
                  radius: Style.space(8)
                  color: root.tint(root.stateColor(root.tempCol ? root.tempCol.state : "blank"), 0.12)
                  border.width: 1
                  border.color: root.tint(root.stateColor(root.tempCol ? root.tempCol.state : "blank"), 0.27)

                  ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Style.space(1)

                    Canvas {
                      id: alertThermo
                      Layout.preferredWidth: Style.space(47)
                      Layout.preferredHeight: Style.space(59)
                      Layout.alignment: Qt.AlignHCenter
                      property real frac: root.thermoFraction(root.tempCol)
                      property string state: root.tempCol ? String(root.tempCol.state || "blank") : "blank"
                      onFracChanged: requestPaint()
                      onStateChanged: requestPaint()
                      onWidthChanged: requestPaint()
                      onHeightChanged: requestPaint()
                      onPaint: root.paintThermo(getContext("2d"), width, height, frac, root.stateColor(state))
                    }

                    Text {
                      Layout.alignment: Qt.AlignHCenter
                      text: "TEMP"
                      color: root.faintText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      font.bold: true
                      font.letterSpacing: 0.6
                    }
                  }
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(2)

                  Text {
                    text: root.cpuAlertPhrase()
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.subtitle
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    text: root.cpuFocusCol ? root.alertSentence(root.cpuFocusCol) : ""
                    color: root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                  }

                  RowLayout {
                    visible: root.cpuCol !== null
                    Layout.fillWidth: true
                    spacing: Style.space(5)

                    Rectangle {
                      Layout.preferredWidth: Style.space(12)
                      Layout.preferredHeight: Style.space(2)
                      color: root.stateColor(root.cpuCol ? root.cpuCol.state : "blank")
                    }

                    Text {
                      text: root.cpuFocusId === "C"
                        ? "CPU usage"
                        : "CPU usage " + (root.cpuCol ? root.valueText(root.cpuCol) : "·")
                      color: root.stateColor(root.cpuCol ? root.cpuCol.state : "blank")
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                  }

                  Rectangle {
                    visible: root.cpuCol !== null
                    Layout.fillWidth: true
                    Layout.preferredHeight: Style.space(4)
                    radius: 2
                    color: root.tint(Commons.Color.popups.text, 0.13)

                    Rectangle {
                      width: parent.width * root.gaugeFraction(root.cpuCol)
                      height: parent.height
                      radius: 2
                      color: root.stateColor(root.cpuCol ? root.cpuCol.state : "blank")
                      Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    }
                  }

                  RowLayout {
                    visible: root.iowaitCol !== null
                    Layout.fillWidth: true
                    spacing: Style.space(5)

                    Rectangle {
                      Layout.preferredWidth: Style.space(12)
                      Layout.preferredHeight: Style.space(2)
                      color: root.stateColor(root.iowaitCol ? root.iowaitCol.state : "blank")
                    }

                    Text {
                      text: "CPU waiting on input/output " + (root.iowaitCol ? root.valueText(root.iowaitCol) : "·")
                      color: root.stateColor(root.iowaitCol ? root.iowaitCol.state : "blank")
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      elide: Text.ElideRight
                      Layout.fillWidth: true
                    }
                  }

                  RowLayout {
                    visible: root.loadCol !== null
                    Layout.fillWidth: true
                    spacing: Style.space(5)

                    Rectangle {
                      Layout.preferredWidth: Style.space(12)
                      Layout.preferredHeight: Style.space(2)
                      color: root.stateColor(root.loadCol ? root.loadCol.state : "blank")
                    }

                    Text {
                      text: "Load average " + (root.loadCol ? root.valueText(root.loadCol) : "·")
                      color: root.stateColor(root.loadCol ? root.loadCol.state : "blank")
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                  }
                }
              }

              Canvas {
                id: alertCpuChart
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Style.space(64)
                Layout.preferredHeight: Style.space(84)
                property var histC: root.histFor("C")
                property var histT: root.histFor("T")
                property string stateC: root.cpuCol ? String(root.cpuCol.state || "blank") : "blank"
                property string stateT: root.tempCol ? String(root.tempCol.state || "blank") : "blank"
                property bool emphasize: root.cpuAlertShown
                onHistCChanged: requestPaint()
                onHistTChanged: requestPaint()
                onStateCChanged: requestPaint()
                onStateTChanged: requestPaint()
                onEmphasizeChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: root.paintCpuChart(getContext("2d"), width, height)
              }

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(4)

                Text {
                  text: root.histCaption(["C", "T"], "samples")
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Item { Layout.fillWidth: true }

                Text {
                  text: root.cpuLegend()
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }

          // --------------------------------------------------- CPU calm block
          Rectangle {
            id: cpuCalmCard
            visible: root.hasCpuGroup && !root.cpuAlertShown
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: cpuCalmColumn.implicitHeight + Style.space(14)
            radius: Style.space(10)
            color: root.tint(Commons.Color.popups.text, 0.025)
            border.width: 1
            border.color: root.tint(Commons.Color.popups.text, 0.18)

            ColumnLayout {
              id: cpuCalmColumn
              x: Style.space(10)
              y: Style.space(7)
              width: parent.width - Style.space(20)
              height: parent.height - Style.space(14)
              spacing: Style.space(3)

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(9)

                Repeater {
                  model: root.cpuStatModel
                  delegate: RowLayout {
                    required property var modelData
                    spacing: Style.space(5)

                    Text {
                      text: modelData.label
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      Layout.alignment: Qt.AlignBaseline
                    }

                    Text {
                      text: modelData.value
                      color: modelData.color
                      font.family: Style.font.family
                      font.pixelSize: Style.font.display
                      font.bold: true
                      font.letterSpacing: -0.5
                      Layout.alignment: Qt.AlignBaseline
                    }
                  }
                }

                Item { Layout.fillWidth: true }
              }

              Rectangle {
                visible: root.cpuCol !== null
                Layout.fillWidth: true
                Layout.preferredHeight: Style.space(4)
                radius: 2
                color: root.tint(Commons.Color.popups.text, 0.13)

                Rectangle {
                  width: parent.width * root.gaugeFraction(root.cpuCol)
                  height: parent.height
                  radius: 2
                  color: root.quietStateColor(root.cpuCol ? root.cpuCol.state : "blank")
                  Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
              }

              Canvas {
                id: calmCpuChart
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Style.space(64)
                Layout.preferredHeight: Style.space(84)
                property var histC: root.histFor("C")
                property var histT: root.histFor("T")
                property string stateC: root.cpuCol ? String(root.cpuCol.state || "blank") : "blank"
                property string stateT: root.tempCol ? String(root.tempCol.state || "blank") : "blank"
                property bool emphasize: root.cpuAlertShown
                onHistCChanged: requestPaint()
                onHistTChanged: requestPaint()
                onStateCChanged: requestPaint()
                onStateTChanged: requestPaint()
                onEmphasizeChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: root.paintCpuChart(getContext("2d"), width, height)
              }

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(4)

                Text {
                  text: root.histCaption(["C", "T"], "samples")
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Item { Layout.fillWidth: true }

                Text {
                  text: root.cpuLegend()
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }

          // ----------------------------------------------------- memory chain
          RowLayout {
            visible: root.hasStorageGroup
            Layout.fillWidth: true
            spacing: Style.space(5)
            Layout.topMargin: Style.space(3)

            Text {
              text: "MEMORY & STORAGE"
              color: root.mutedText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 0.6
            }

            Text {
              text: "RAM · swap on disk · root disk"
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              Layout.fillWidth: true
            }
          }

          RowLayout {
            visible: root.hasStorageGroup
            Layout.fillWidth: true
            spacing: Style.space(2)
            Layout.preferredHeight: Style.space(50)

            Rectangle {
              id: memCard
              visible: root.memCol !== null
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: Style.space(7)
              color: root.tint(root.quietStateColor(root.memCol ? root.memCol.state : "blank"), 0.05)
              border.width: 1
              border.color: root.tint(root.quietStateColor(root.memCol ? root.memCol.state : "blank"), 0.23)

              ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                anchors.topMargin: Style.space(4)
                anchors.bottomMargin: Style.space(3)
                spacing: Style.space(1)

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    text: "RAM"
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    text: root.hideValueFor("M") ? "" : (root.memCol ? root.valueText(root.memCol) : "·")
                    color: root.quietStateColor(root.memCol ? root.memCol.state : "blank")
                    font.family: Style.font.family
                    font.pixelSize: Style.font.title
                    font.bold: true
                  }
                }

                Rectangle {
                  Layout.fillWidth: true
                  Layout.preferredHeight: Style.space(5)
                  radius: 3
                  color: root.tint(Commons.Color.popups.text, 0.13)

                  Rectangle {
                    width: parent.width * root.gaugeFraction(root.memCol)
                    height: parent.height
                    radius: 3
                    color: root.quietStateColor(root.memCol ? root.memCol.state : "blank")
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                  }
                }

                Text {
                  text: "used"
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }



            Rectangle {
              id: swapCard
              visible: root.swapCol !== null
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: Style.space(7)
              color: root.tint(root.quietStateColor(root.swapCol ? root.swapCol.state : "blank"), 0.05)
              border.width: 1
              border.color: root.tint(root.quietStateColor(root.swapCol ? root.swapCol.state : "blank"), 0.23)

              ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                anchors.topMargin: Style.space(4)
                anchors.bottomMargin: Style.space(3)
                spacing: Style.space(1)

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    text: "Swap"
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    text: root.hideValueFor("S") ? "" : (root.swapCol ? root.valueText(root.swapCol) : "·")
                    color: root.quietStateColor(root.swapCol ? root.swapCol.state : "blank")
                    font.family: Style.font.family
                    font.pixelSize: Style.font.title
                    font.bold: true
                  }
                }

                Rectangle {
                  Layout.fillWidth: true
                  Layout.preferredHeight: Style.space(5)
                  radius: 3
                  color: root.tint(Commons.Color.popups.text, 0.13)

                  Rectangle {
                    width: parent.width * root.gaugeFraction(root.swapCol)
                    height: parent.height
                    radius: 3
                    color: root.quietStateColor(root.swapCol ? root.swapCol.state : "blank")
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                  }
                }

                Text {
                  text: "on disk"
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }



            Rectangle {
              id: diskCard
              visible: root.diskCol !== null
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: Style.space(7)
              color: root.tint(root.quietStateColor(root.diskCol ? root.diskCol.state : "blank"), 0.05)
              border.width: 1
              border.color: root.tint(root.quietStateColor(root.diskCol ? root.diskCol.state : "blank"), 0.23)

              ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                anchors.topMargin: Style.space(4)
                anchors.bottomMargin: Style.space(3)
                spacing: Style.space(1)

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    text: "Disk"
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    text: root.hideValueFor("U") ? "" : (root.diskCol ? root.valueText(root.diskCol) : "·")
                    color: root.quietStateColor(root.diskCol ? root.diskCol.state : "blank")
                    font.family: Style.font.family
                    font.pixelSize: Style.font.title
                    font.bold: true
                  }
                }

                Rectangle {
                  Layout.fillWidth: true
                  Layout.preferredHeight: Style.space(5)
                  radius: 3
                  color: root.tint(Commons.Color.popups.text, 0.13)

                  Rectangle {
                    width: parent.width * root.gaugeFraction(root.diskCol)
                    height: parent.height
                    radius: 3
                    color: root.quietStateColor(root.diskCol ? root.diskCol.state : "blank")
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                  }
                }

                Text {
                  text: "root volume"
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }

          // --------------------------------------------------- network route
          RowLayout {
            visible: root.hasNetworkGroup
            Layout.fillWidth: true
            spacing: Style.space(5)
            Layout.topMargin: Style.space(3)

            Text {
              text: "NETWORK CHECKS"
              color: root.mutedText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 0.6
            }

            Text {
              text: root.netSubtitle()
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              Layout.fillWidth: true
              elide: Text.ElideRight
            }
          }

          RowLayout {
            visible: root.hasNetworkGroup
            Layout.fillWidth: true
            spacing: Style.space(4)
            Layout.preferredHeight: Style.space(61)

            ColumnLayout {
              Layout.preferredWidth: Style.space(30)
              Layout.alignment: Qt.AlignVCenter
              spacing: 0

              Text {
                text: "You"
                color: root.tint(Commons.Color.popups.text, 0.88)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
              }

              Text {
                text: "local"
                color: root.faintText
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                Layout.alignment: Qt.AlignHCenter
              }
            }

            ColumnLayout {
              visible: root.gatewayCol !== null
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: Style.space(2)


              Canvas {
                id: gatewayLink
                Layout.fillWidth: true
                Layout.preferredHeight: Style.space(13)
                property string state: root.gatewayCol ? String(root.gatewayCol.state || "blank") : "blank"
                onStateChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: root.paintLink(getContext("2d"), width, height, root.quietStateColor(state))
              }
            }

            ColumnLayout {
              visible: root.gatewayCol !== null
              Layout.preferredWidth: Style.space(64)
              Layout.alignment: Qt.AlignVCenter
              spacing: 0

              Canvas {
                Layout.preferredWidth: Style.space(26)
                Layout.preferredHeight: Style.space(24)
                Layout.alignment: Qt.AlignHCenter
                property string state: root.gatewayCol ? String(root.gatewayCol.state || "blank") : "blank"
                onStateChanged: requestPaint()
                onPaint: root.paintRouter(getContext("2d"), width, height, root.quietStateColor(state))
              }

              Text {
                text: "Gateway"
                color: root.tint(Commons.Color.popups.text, 0.88)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
              }

              Text {
                text: root.gatewayCaption()
                color: root.quietStateColor(root.gatewayCol ? root.gatewayCol.state : "blank")
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
              }
            }

            ColumnLayout {
              visible: root.netCol !== null
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: Style.space(2)


              Canvas {
                id: internetLink
                Layout.fillWidth: true
                Layout.preferredHeight: Style.space(13)
                property string state: root.netCol ? String(root.netCol.state || "blank") : "blank"
                onStateChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: root.paintLink(getContext("2d"), width, height, root.quietStateColor(state))
              }
            }

            ColumnLayout {
              visible: root.netCol !== null
              Layout.preferredWidth: Style.space(64)
              Layout.alignment: Qt.AlignVCenter
              spacing: 0

              Canvas {
                Layout.preferredWidth: Style.space(26)
                Layout.preferredHeight: Style.space(24)
                Layout.alignment: Qt.AlignHCenter
                property string state: root.netCol ? String(root.netCol.state || "blank") : "blank"
                onStateChanged: requestPaint()
                onPaint: root.paintGlobe(getContext("2d"), width, height, root.quietStateColor(state))
              }

              Text {
                text: "Internet"
                color: root.tint(Commons.Color.popups.text, 0.88)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
              }

              Text {
                text: root.networkCaption()
                color: root.quietStateColor(root.netCol ? root.netCol.state : "blank")
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
              }
            }
          }

          Item {
            visible: root.hasNetworkGroup
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(72)

            Canvas {
              id: netChart
              anchors.fill: parent
              property var histN: root.histFor("N")
              property var histG: root.histFor("G")
              property string stateN: root.netCol ? String(root.netCol.state || "blank") : "blank"
              property string stateG: root.gatewayCol ? String(root.gatewayCol.state || "blank") : "blank"
              onHistNChanged: requestPaint()
              onHistGChanged: requestPaint()
              onStateNChanged: requestPaint()
              onStateGChanged: requestPaint()
              onWidthChanged: requestPaint()
              onHeightChanged: requestPaint()
              onPaint: root.paintNetChart(getContext("2d"), width, height)
            }

            Text {
              anchors.centerIn: parent
              visible: root.histCount(["N", "G"]) < 2
              text: "collecting ping history…"
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          RowLayout {
            visible: root.hasNetworkGroup
            Layout.fillWidth: true
            spacing: Style.space(4)

            Text {
              text: root.histCaption(["N", "G"], "pings")
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Item { Layout.fillWidth: true }

            Text {
              text: root.netLegend()
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              horizontalAlignment: Text.AlignRight
              elide: Text.ElideRight
              Layout.maximumWidth: root.contentWidth * 0.55
            }
          }

          // ---------------------------------------------------- other metrics
          Text {
            visible: root.otherRows.length > 0
            text: "OTHER"
            color: root.mutedText
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 0.6
            Layout.topMargin: Style.space(3)
          }

          Flow {
            visible: root.otherRows.length > 0
            Layout.fillWidth: true
            spacing: Style.space(5)

            Repeater {
              model: root.otherRows

              delegate: Rectangle {
                id: otherMetric
                required property var modelData
                readonly property string state: String(modelData.state || "blank")
                readonly property color ink: root.quietStateColor(state)

                width: (root.contentWidth - Style.space(5)) / 2
                height: Style.space(42)
                radius: Style.space(7)
                color: root.tint(ink, 0.05)
                border.width: 1
                border.color: root.tint(ink, 0.27)

                RowLayout {
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  spacing: Style.space(4)

                  Text {
                    text: root.labelText(otherMetric.modelData)
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    text: root.valueText(otherMetric.modelData)
                    color: otherMetric.ink
                    font.family: Style.font.family
                    font.pixelSize: Style.font.subtitle
                    font.bold: true
                  }
                }
              }
            }
          }

          // ---------------------------------------------------------- errors
          Text {
            visible: root.rows.length === 0
            Layout.fillWidth: true
            text: root.missingBinary
              ? "lmon helper is unavailable.\nReinstall the plugin, then click again."
              : (root.error !== "" ? "lmon: " + root.error : "lmon: waiting for sample")
            color: root.error !== "" ? root.critColor : root.idleColor
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
          }

          // ---------------------------------------------------------- footer
          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.spacing.controlHeight
            spacing: Style.space(8)
            Layout.topMargin: Style.space(3)

            Text {
              text: "Esc · close"
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            Rectangle {
              id: tuiButton
              Layout.preferredWidth: tuiLabel.implicitWidth + Style.spacing.controlPaddingX * 2
              Layout.preferredHeight: Style.spacing.controlHeight
              Layout.alignment: Qt.AlignVCenter
              radius: Math.min(Style.cornerRadius, Style.space(8))
              color: root.tint(root.okColor, tuiHover.containsMouse ? 0.25 : 0.14)
              border.width: 1
              border.color: root.tint(root.okColor, tuiHover.containsMouse ? 0.9 : 0.55)

              Text {
                id: tuiLabel
                anchors.centerIn: parent
                text: root.missingBinary ? "Install guide →" : "lmon →"
                color: root.okColor
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              MouseArea {
                id: tuiHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openTerminal()
              }
            }
          }
        }
      }
    }
  }
}
