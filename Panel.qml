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

  readonly property string uiLanguage: String(Commons.I18n.language || "en").toLowerCase()
  readonly property bool uiRussian: root.uiLanguage.indexOf("ru") === 0

  function tr(en, ru) { return root.uiRussian ? ru : en }

  // Russian plural forms: 1 замер / 2 замера / 5 замеров.
  function ruPlural(n, one, few, many) {
    var a = Math.abs(Number(n)) % 100
    var b = a % 10
    if (a > 10 && a < 20) return many
    if (b > 1 && b < 5) return few
    if (b === 1) return one
    return many
  }

  readonly property int panelWidth: Style.space(376)
  // Half the stock card padding, as requested: tighter top/sides but still symmetric.
  readonly property int panelPad: Math.round(Style.spacing.popupPadding / 2)
  // KeyboardPanel already removes its own card padding from the area it
  // gives us. This column starts at panelPad inside that area, so its width
  // must stop another panelPad before the right edge. Otherwise the content
  // runs into the border and the rightmost glyph looks clipped.
  // Actual width of the column inside KeyboardPanel padding/border.
  // Updated in contentColumn.onWidthChanged: a direct binding across the
  // content Component did not re-evaluate (it stayed 0).
  property int contentWidth: 0
  // The popup height is deliberately stable: warning cards come and go,
  // the window must not jump. The CPU chart is the flexible row and fills
  // whatever is left when the alert is absent.
  readonly property int panelHeight: Style.space(650)
  readonly property int historyLimit: 30
  // The requested one-or-two-point reduction from the theme's type scale.
  readonly property int uiFontDisplay: Math.max(8, Style.font.display - 2)
  readonly property int uiFontHeading: Math.max(8, Style.font.heading - 2)
  readonly property int uiFontSubtitle: Math.max(8, Style.font.subtitle - 1)
  readonly property int uiFontBody: Math.max(8, Style.font.body - 1)
  readonly property int uiFontBodySmall: Math.max(8, Style.font.bodySmall - 1)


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
    if (id === "N" || id === "G" || id === "A") return s + root.tr("ms", "мс")
    if (id === "T" || id === "H") return s + "°"
    return s
  }

  function labelText(col) {
    var id = String(col.id || "").toUpperCase()
    if (id === "N") return root.tr("Internet", "Интернет")
    if (id === "G") return root.tr("Gateway", "Шлюз")
    if (id === "C") return "CPU"
    if (id === "L") return root.tr("Load", "Нагрузка")
    if (id === "M") return root.tr("Memory", "Память")
    if (id === "T") return root.tr("CPU temp", "Темп. CPU")
    if (id === "U") return root.tr("Disk", "Диск")
    if (id === "S") return root.tr("Swap", "Подкачка")
    if (id === "I") return root.tr("I/O wait", "Ожидание I/O")
    if (id === "P") return "GPU"
    if (id === "B") return root.tr("Battery", "Батарея")
    if (id === "F") return root.tr("Fan", "Вентилятор")
    if (id === "H") return root.tr("GPU temp", "Темп. GPU")
    if (id === "A") return root.tr("Disk latency", "Задержка диска")
    if (id === "K") return root.tr("Disk busy", "Занятость диска")
    if (id === "Q") return root.tr("Disk queue", "Очередь диска")
    if (id === "R") return "RX"
    if (id === "J") return "TX"
    if (id === "E") return root.tr("Net err", "Ошибки сети")
    if (id === "W") return root.tr("GPU power", "Мощность GPU")
    if (id === "V") return root.tr("NVMe temp", "Темп. NVMe")
    if (id === "Z") return root.tr("Memory pressure", "Нехватка памяти")
    if (id === "O") return root.tr("Failed units", "Сбойные юниты")
    if (id === "X") return root.tr("Reboot needed", "Требуется перезагрузка")
    if (id === "PW") return root.tr("CPU power", "Мощность CPU")
    if (id === "WR") return root.tr("NVMe wear", "Износ NVMe")
    return String(col.head || col.id || root.tr("metric", "метрика"))
  }

  function readableName(col) {
    if (!col) return ""
    var id = String(col.id || "").toUpperCase()
    if (id === "N") return root.tr("Internet latency", "Задержка интернета")
    if (id === "G") return root.tr("Gateway latency", "Задержка шлюза")
    if (id === "C") return root.tr("CPU usage", "Загрузка CPU")
    if (id === "L") return root.tr("Load average", "Средняя нагрузка")
    if (id === "M") return root.tr("Memory usage", "Занятая память")
    if (id === "T") return root.tr("CPU temperature", "Температура CPU")
    if (id === "U") return root.tr("Disk usage", "Занятость диска")
    if (id === "S") return root.tr("Swap usage", "Использование подкачки")
    if (id === "I") return root.tr("CPU I/O wait", "Ожидание ввода-вывода CPU")
    if (id === "P") return root.tr("GPU usage", "Загрузка GPU")
    if (id === "H") return root.tr("GPU temperature", "Температура GPU")
    if (id === "B") return root.tr("Battery", "Батарея")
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
    if (key === "N" || key === "G" || key === "A") return s + root.tr(" ms", " мс")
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
    if (!col) return root.tr("All clear", "Всё в порядке")
    var id = String(col.id || "").toUpperCase()
    var state = String(col.state || "blank")
    if (state === "no_reply") {
      if (id === "N") return root.tr("Internet is not responding", "Интернет не отвечает")
      if (id === "G") return root.tr("Gateway is not responding", "Шлюз не отвечает")
      return root.uiRussian ? root.readableName(col) + " не отвечает" : root.readableName(col) + " has no reply"
    }
    if (id === "B") return root.tr("Battery is low", "Батарея разряжена")
    if (root.uiRussian) {
      if (id === "C") return "CPU загружен"
      if (id === "T") return "CPU перегревается"
      if (id === "L") return "Большая нагрузка на CPU"
      if (id === "M") return "Мало памяти"
      if (id === "U") return "Мало места на диске"
      if (id === "S") return "Подкачка заполнена"
      if (id === "I") return "CPU ждёт ввода-вывода"
      if (id === "P") return "GPU загружен"
      if (id === "H") return "GPU перегревается"
      if (id === "F") return "Высокая скорость вентилятора"
      return root.readableName(col) + ": выше нормы"
    }
    return root.readableName(col) + " is high"
  }

  function alertSentence(col) {
    if (!col) return ""
    if (String(col.state || "blank") === "no_reply") return root.tr("No reply from the probe.", "Нет ответа на ping.")
    var lim = root.limitTextFor(col)
    if (lim !== "") {
      var critical = root.severityRank(String(col.state || "blank")) >= 3
      if (root.uiRussian)
        return (critical ? "Достигнут критический порог " : "Достигнут порог предупреждения ") + lim + "."
      return "At or above the " + lim + " " + (critical ? "critical" : "warning") + " threshold."
    }
    return root.tr("Out of range.", "Вне нормы.")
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
    if (!root.primaryIssue) return root.tr("All clear", "Всё в порядке")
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
      var text = root.uiRussian ? root.okCount + " в норме" : root.okCount + " in normal range"
      if (na > 0) text += root.uiRussian ? " · " + na + " н/д" : " · " + na + " N/A"
      return text
    }
    // The value and the limit are shown once, inside the alert card.
    // The header only names the culprit; do not repeat the same number here.
    var detail = ""
    if (root.issueCount > 1) detail = root.uiRussian ? "+" + (root.issueCount - 1) + " ещё" : "+" + (root.issueCount - 1) + " more"
    return detail
  }


  function summarySentence(col) {
    if (!col) return ""
    if (String(col.state || "blank") === "no_reply") return root.tr("No reply from the probe.", "Нет ответа на ping.")
    var lim = root.limitTextFor(col)
    if (lim !== "") {
      var critical = root.severityRank(String(col.state || "blank")) >= 3
      return (critical ? root.tr("Critical threshold: ", "Критический порог: ") : root.tr("Warning threshold: ", "Порог предупреждения: ")) + lim + "."
    }
    return root.tr("Out of range.", "Вне нормы.")
  }

  readonly property string summarySecondary: {
    if (!root.primaryIssue) return root.summaryDetail
    var sentence = root.summarySentence(root.primaryIssue)
    if (root.summaryDetail === "") return sentence
    return sentence + " · " + root.summaryDetail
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
  readonly property bool networkHasBoth: root.netCol !== null && root.gatewayCol !== null
  readonly property int networkLinkWidth: Math.max(0, Math.floor((root.contentWidth - 3 * Style.space(64) - 4 * Style.space(4)) / 2))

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
    var names = root.uiRussian ? ["CPU", "темп.", "нагрузка"] : ["CPU", "temp", "load"]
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
    return root.cpuCol ? root.tr("CPU usage", "Загрузка CPU") : ""
  }

  function cpuAlertPhrase() {
    if (!root.cpuFocusCol) return ""
    var id = String(root.cpuFocusCol.id || "").toUpperCase()
    if (root.uiRussian) {
      if (id === "T") return "CPU перегревается"
      if (id === "C") return "CPU сильно загружен"
      if (id === "I") return "CPU ждёт ввода-вывода"
      if (id === "L") return "Очередь CPU большая"
    } else {
      if (id === "T") return "CPU is getting hot"
      if (id === "C") return "CPU is working hard"
      if (id === "I") return "CPU is waiting on input/output"
      if (id === "L") return "CPU queue is long"
    }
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
    if (n < 2) return root.tr("history · collecting…", "история · сбор…")
    if (root.uiRussian) {
      var forms = noun === "pings" ? ["пинг", "пинга", "пингов"] : ["замер", "замера", "замеров"]
      return "последние " + n + " " + root.ruPlural(n, forms[0], forms[1], forms[2])
    }
    return "last " + n + " " + noun
  }

  function chartY(v, minV, maxV, h) {
    var pad = 6
    var f = (Number(v) - minV) / (maxV - minV)
    if (!isFinite(f)) f = 0
    f = Math.max(0, Math.min(1, f))
    return h - pad - f * (h - pad * 2)
  }

  function paintHistogram(ctx, samples, span, plotW, h, minV, maxV, color) {
    if (!samples || samples.length === 0 || plotW <= 0) return
    var slot = plotW / Math.max(1, span)
    var barW = Math.max(2, Math.min(Style.space(8), Math.floor(slot * 0.68)))
    var offset = span - samples.length
    var base = root.chartY(minV, minV, maxV, h)
    ctx.save()
    for (var i = 0; i < samples.length; i++) {
      if (samples[i].v === null || samples[i].v === undefined) continue
      var value = Number(samples[i].v)
      if (!isFinite(value)) continue
      var y = root.chartY(value, minV, maxV, h)
      var barH = Math.round(base - y)
      if (barH < 1) continue
      var x = Math.round((i + offset) * slot + (slot - barW) / 2)
      // Colour each historical sample by its own state: one high sample must
      // not repaint the whole history red.
      var sampleState = String(samples[i].s || "")
      ctx.fillStyle = sampleState === "" ? color : root.quietStateColor(sampleState)
      ctx.fillRect(x, Math.round(y), barW, barH)
    }
    ctx.restore()
  }

  function paintCpuChart(ctx, w, h) {
    if (!ctx || w <= 0 || h <= 0) return
    ctx.reset()
    var cS = root.histFor("C")
    var emphasize = root.cpuAlertShown
    var cState = root.cpuCol ? String(root.cpuCol.state || "blank") : "blank"
    var cColor = emphasize ? root.stateColor(cState) : root.quietStateColor(cState)
    var axisInk = root.tint(Commons.Color.popups.text, 0.78)
    var gridInk = root.tint(Commons.Color.popups.text, 0.10)
    var axisLeft = Style.space(36)
    var plotW = Math.max(10, w - axisLeft)
    var axisFont = "600 " + root.uiFontBody + "px " + Style.font.family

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

    ctx.save()
    ctx.translate(axisLeft, 0)
    root.paintHistogram(ctx, cS, root.historyLimit, plotW, h, 0, 100, cColor)
    ctx.restore()

    ctx.save()
    ctx.font = axisFont
    ctx.textBaseline = "middle"
    ctx.fillStyle = axisInk
    ctx.textAlign = "left"
    ctx.fillText("100%", 0, root.chartY(100, 0, 100, h))
    ctx.fillText("50", 0, root.chartY(50, 0, 100, h))
    ctx.fillText("0", 0, root.chartY(0, 0, 100, h))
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
    if (Math.max(nS.length, gS.length) === 0) return
    var span = root.historyLimit
    var axisLeft = Style.space(38)
    var plotW = Math.max(10, w - axisLeft)
    var axisFont = "600 " + root.uiFontBody + "px " + Style.font.family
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
      if (lastLabelY > -500 && Math.abs(tickY - lastLabelY) < root.uiFontBody * 1.25) continue
      lastLabelY = tickY
      var label = String(tick) + (tick === scaleMax ? root.tr("ms", "мс") : "")
      ctx.fillText(label, 0, tickY)
    }
    ctx.restore()

    var both = root.netCol !== null && root.gatewayCol !== null
    var slot = plotW / Math.max(1, span)
    var groupW = Math.max(2, Math.floor(slot * 0.82))
    var innerGap = Math.max(1, Math.floor(slot * 0.10))
    var netW = Math.max(1, Math.floor((groupW - innerGap) * 0.62))
    var gatewayW = Math.max(1, groupW - innerGap - netW)
    var singleW = Math.max(2, Math.min(Style.space(8), Math.floor(slot * 0.68)))
    var nOff = span - nS.length
    var gOff = span - gS.length
    var base = root.chartY(0, 0, scaleMax, h)

    function drawBar(x, value, barW, color) {
      if (value === null || value === undefined) return
      var y = root.chartY(Number(value), 0, scaleMax, h)
      var barH = Math.round(base - y)
      if (barH < 1) return
      ctx.fillStyle = color
      ctx.fillRect(Math.round(x), Math.round(y), Math.max(1, Math.round(barW)), barH)
    }

    ctx.save()
    ctx.translate(axisLeft, 0)
    for (var i = 0; i < span; i++) {
      if (both) {
        var groupX = i * slot + (slot - groupW) / 2
        if (i >= nOff) drawBar(groupX, nS[i - nOff].v, netW,
          root.quietStateColor(String(nS[i - nOff].s || "ok")))
        if (i >= gOff) drawBar(groupX + netW + innerGap, gS[i - gOff].v, gatewayW,
          root.quietStateColor(String(gS[i - gOff].s || "ok")))
      } else if (root.netCol !== null) {
        if (i >= nOff) drawBar(i * slot + (slot - singleW) / 2, nS[i - nOff].v, singleW,
          root.quietStateColor(String(nS[i - nOff].s || "ok")))
      } else {
        if (i >= gOff) drawBar(i * slot + (slot - singleW) / 2, gS[i - gOff].v, singleW,
          root.quietStateColor(String(gS[i - gOff].s || "ok")))
      }
    }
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
    ctx.fillStyle = root.tint(color, 0.10)
    ctx.lineWidth = 1.5
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.beginPath()
    ctx.arc(cx, cy, r, 0, Math.PI * 2)
    ctx.fill()
    ctx.stroke()
    // Symmetric central meridian (a lens, not an off-centre ellipse).
    ctx.beginPath()
    ctx.moveTo(cx, cy - r)
    ctx.bezierCurveTo(cx + r * 0.52, cy - r * 0.40, cx + r * 0.52, cy + r * 0.40, cx, cy + r)
    ctx.bezierCurveTo(cx - r * 0.52, cy + r * 0.40, cx - r * 0.52, cy - r * 0.40, cx, cy - r)
    ctx.stroke()
    ctx.beginPath()
    ctx.moveTo(cx - r, cy)
    ctx.lineTo(cx + r, cy)
    ctx.stroke()
    // Two latitude chords clipped to the circle.
    var lat = r * 0.45
    var chord = Math.sqrt(Math.max(0, r * r - lat * lat))
    ctx.lineWidth = 1.2
    ctx.beginPath()
    ctx.moveTo(cx - chord, cy - lat)
    ctx.lineTo(cx + chord, cy - lat)
    ctx.moveTo(cx - chord, cy + lat)
    ctx.lineTo(cx + chord, cy + lat)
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
    var n = root.netCol !== null
    var g = root.gatewayCol !== null
    if (n && g) return root.tr("wide internet · narrow gateway", "интернет шире · шлюз уже")
    if (n) return root.tr("internet", "интернет")
    if (g) return root.tr("gateway", "шлюз")
    return ""
  }

  function gatewayCaption() {
    if (!root.gatewayCol) return ""
    return root.hideValueFor("G") ? "" : root.valueText(root.gatewayCol)
  }

  function networkCaption() {
    if (!root.netCol) return ""
    return root.hideValueFor("N") ? "" : root.valueText(root.netCol)
  }

  function netSubtitle() {
    var out = []
    if (root.gatewayCol !== null) out.push(root.tr("gateway", "шлюз"))
    if (root.netCol !== null) out.push(root.tr("internet", "интернет"))
    return out.length > 0 ? root.tr("ping: ", "пинг: ") + out.join(" → ") : ""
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
      if (root.hostWidget && typeof root.hostWidget.retrySetup === "function") root.hostWidget.retrySetup()
      else Qt.openUrlExternally("https://github.com/martiyanov/lmon#install")
      root.close()
      return
    }
    // Enter and the lmon button must never launch a helper until setup has
    // verified it (or while a retry is replacing it).
    if (!root.hostWidget || root.hostWidget.helperReady !== true) {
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
    padding: Math.max(4, root.panelPad - 2)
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
          width: parent.width - root.panelPad * 2
          height: root.panelHeight - root.panelPad * 2
          spacing: Style.space(5)
          onWidthChanged: root.contentWidth = Math.round(width)

          // --------------------------------------------------------- header
          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(22)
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
              font.pixelSize: root.uiFontHeading
              font.bold: true
              font.letterSpacing: 0.5
              Layout.alignment: Qt.AlignVCenter
            }

            Text {
              text: root.tr("system pulse", "системный пульс")
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBodySmall
              font.capitalization: Font.AllUppercase
              Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            Text {
              text: "×"
              color: root.tint(Commons.Color.popups.text, 0.64)
              font.family: Style.font.family
              font.pixelSize: root.uiFontHeading
              Layout.alignment: Qt.AlignVCenter
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.close()
              }
            }
          }

          // -------------------------------------------------------- summary
          // Persistent summary card: the same fixed height for calm and alert
          // states, so the sections below never jump when an issue appears.
          Rectangle {
            id: summaryCard
            visible: root.rows.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(56)
            radius: Style.space(10)
            color: root.tint(root.summaryColor, root.primaryIssue ? 0.08 : 0.035)
            border.width: 1
            border.color: root.tint(root.summaryColor, root.primaryIssue ? 0.50 : 0.22)

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              anchors.topMargin: Style.space(6)
              anchors.bottomMargin: Style.space(6)
              spacing: Style.space(10)

              Text {
                text: root.summaryGlyph
                color: root.summaryColor
                font.family: Style.font.family
                font.pixelSize: root.uiFontHeading
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.space(1)

                Text {
                  text: root.summaryTitle
                  color: root.summaryColor
                  font.family: Style.font.family
                  font.pixelSize: root.uiFontHeading
                  font.bold: true
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(8)

                  Text {
                    text: root.summarySecondary
                    color: root.primaryIssue ? root.mutedText : root.faintText
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontBodySmall
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                  }

                  Text {
                    visible: root.primaryIssue !== null
                    text: root.primaryIssue ? root.valueText(root.primaryIssue) : ""
                    color: root.summaryColor
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontDisplay
                    font.bold: true
                    font.letterSpacing: -0.5
                    Layout.alignment: Qt.AlignVCenter
                  }
                }
              }
            }
          }


          // --------------------------------------------------------- CPU slot
          // GPT audit fix: the outer ColumnLayout sees one fixed-height zone.
          // Both cards fill this same rectangle; visibility alone switches them.
          Item {
            id: cpuSlot
            visible: root.hasCpuGroup
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumHeight: Style.space(230)
            Layout.preferredHeight: Style.space(230)
            Layout.maximumHeight: Style.space(230)

              // --------------------------------------------------- CPU alert card
              Rectangle {
                id: cpuAlertCard
                visible: root.cpuAlertShown
                anchors.fill: parent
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
                      font.pixelSize: root.uiFontBodySmall
                      font.bold: true
                      Layout.alignment: Qt.AlignBaseline
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                      text: root.cpuFocusCol ? root.valueText(root.cpuFocusCol) : "·"
                      color: root.cpuAlertColor
                      font.family: Style.font.family
                      font.pixelSize: root.uiFontDisplay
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
                          text: root.tr("TEMP", "ТЕМП.")
                          color: root.faintText
                          font.family: Style.font.family
                          font.pixelSize: root.uiFontBodySmall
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
                        font.pixelSize: root.uiFontSubtitle
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                      }

                      Text {
                        text: root.cpuFocusCol ? root.alertSentence(root.cpuFocusCol) : ""
                        color: root.mutedText
                        font.family: Style.font.family
                        font.pixelSize: root.uiFontBodySmall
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
                            ? root.tr("CPU usage", "Загрузка CPU")
                            : root.tr("CPU usage ", "Загрузка CPU ") + (root.cpuCol ? root.valueText(root.cpuCol) : "·")
                          color: root.stateColor(root.cpuCol ? root.cpuCol.state : "blank")
                          font.family: Style.font.family
                          font.pixelSize: root.uiFontBodySmall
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
                          text: root.tr("CPU waiting on input/output ", "CPU ждёт ввода-вывода ") + (root.iowaitCol ? root.valueText(root.iowaitCol) : "·")
                          color: root.stateColor(root.iowaitCol ? root.iowaitCol.state : "blank")
                          font.family: Style.font.family
                          font.pixelSize: root.uiFontBodySmall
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
                          text: root.tr("Load average ", "Средняя нагрузка ") + (root.loadCol ? root.valueText(root.loadCol) : "·")
                          color: root.stateColor(root.loadCol ? root.loadCol.state : "blank")
                          font.family: Style.font.family
                          font.pixelSize: root.uiFontBodySmall
                        }
                      }
                    }
                  }

                  Canvas {
                    id: alertCpuChart
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: Style.space(58)
                    Layout.preferredHeight: Style.space(58)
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
                      font.pixelSize: root.uiFontBodySmall
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                      text: root.cpuLegend()
                      color: root.faintText
                      font.family: Style.font.family
                      font.pixelSize: root.uiFontBodySmall
                    }
                  }

                }
              }

              // --------------------------------------------------- CPU calm block
              Rectangle {
                id: cpuCalmCard
                visible: root.hasCpuGroup && !root.cpuAlertShown
                anchors.fill: parent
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
                          font.pixelSize: root.uiFontBodySmall
                          Layout.alignment: Qt.AlignBaseline
                        }

                        Text {
                          text: modelData.value
                          color: modelData.color
                          font.family: Style.font.family
                          font.pixelSize: root.uiFontDisplay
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
                      font.pixelSize: root.uiFontBodySmall
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                      text: root.cpuLegend()
                      color: root.faintText
                      font.family: Style.font.family
                      font.pixelSize: root.uiFontBodySmall
                    }
                  }
                }
              }
          }

          // ----------------------------------------------------- memory chain
          RowLayout {
            visible: root.hasStorageGroup
            Layout.fillWidth: true
            spacing: Style.space(5)
            Layout.topMargin: Style.space(5)

            Text {
              text: root.tr("MEMORY & STORAGE", "ПАМЯТЬ И ДИСК")
              color: root.mutedText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBody
              font.bold: true
              font.letterSpacing: 0.6
            }

          }

          RowLayout {
            visible: root.hasStorageGroup
            Layout.fillWidth: true
            spacing: Style.space(2)
            Layout.fillHeight: false
            Layout.minimumHeight: Style.space(56)
            Layout.preferredHeight: Style.space(56)
            Layout.maximumHeight: Style.space(56)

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
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                anchors.topMargin: Style.space(4)
                anchors.bottomMargin: Style.space(3)
                spacing: Style.space(1)

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    text: root.tr("RAM", "ОЗУ")
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontSubtitle
                    font.bold: true
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    text: root.hideValueFor("M") ? "" : (root.memCol ? root.valueText(root.memCol) : "·")
                    color: root.quietStateColor(root.memCol ? root.memCol.state : "blank")
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontHeading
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
                  text: root.tr("used", "занято")
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: root.uiFontBodySmall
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
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                anchors.topMargin: Style.space(4)
                anchors.bottomMargin: Style.space(3)
                spacing: Style.space(1)

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    text: root.tr("Swap", "Подкачка")
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontSubtitle
                    font.bold: true
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    text: root.hideValueFor("S") ? "" : (root.swapCol ? root.valueText(root.swapCol) : "·")
                    color: root.quietStateColor(root.swapCol ? root.swapCol.state : "blank")
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontHeading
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
                  text: root.tr("on disk", "на диске")
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: root.uiFontBodySmall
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
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                anchors.topMargin: Style.space(4)
                anchors.bottomMargin: Style.space(3)
                spacing: Style.space(1)

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    text: root.tr("Disk", "Диск")
                    color: root.tint(Commons.Color.popups.text, 0.88)
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontSubtitle
                    font.bold: true
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    text: root.hideValueFor("U") ? "" : (root.diskCol ? root.valueText(root.diskCol) : "·")
                    color: root.quietStateColor(root.diskCol ? root.diskCol.state : "blank")
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontHeading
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
                  text: root.tr("root volume", "корневой")
                  color: root.faintText
                  font.family: Style.font.family
                  font.pixelSize: root.uiFontBodySmall
                }
              }
            }
          }

          // --------------------------------------------------- network route
          RowLayout {
            visible: root.hasNetworkGroup
            Layout.fillWidth: true
            spacing: Style.space(5)
            Layout.topMargin: Style.space(5)

            Text {
              text: root.tr("NETWORK CHECKS", "ПРОВЕРКА СЕТИ")
              color: root.mutedText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBody
              font.bold: true
              font.letterSpacing: 0.6
            }

            Text {
              text: root.netSubtitle()
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBodySmall
              Layout.fillWidth: true
              elide: Text.ElideRight
            }
          }

          RowLayout {
            visible: root.hasNetworkGroup
            Layout.fillWidth: true
            spacing: Style.space(4)
            Layout.preferredHeight: Style.space(68)
            ColumnLayout {
              Layout.preferredWidth: Style.space(64)
              Layout.minimumWidth: Style.space(64)
              Layout.maximumWidth: Style.space(64)
              Layout.alignment: Qt.AlignVCenter
              spacing: 0

              Text {
                text: root.tr("You", "Вы")
                color: root.tint(Commons.Color.popups.text, 0.88)
                font.family: Style.font.family
                font.pixelSize: root.uiFontSubtitle
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
              }

              Text {
                text: root.tr("local", "локально")
                color: root.faintText
                font.family: Style.font.family
                font.pixelSize: root.uiFontBodySmall
                Layout.alignment: Qt.AlignHCenter
              }
            }

            ColumnLayout {
              visible: root.gatewayCol !== null
              Layout.fillWidth: !root.networkHasBoth
              Layout.preferredWidth: root.networkHasBoth ? root.networkLinkWidth : -1
              Layout.minimumWidth: root.networkHasBoth ? root.networkLinkWidth : -1
              Layout.maximumWidth: root.networkHasBoth ? root.networkLinkWidth : Number.POSITIVE_INFINITY
              Layout.alignment: Qt.AlignVCenter
              spacing: Style.space(2)

              Text {
                text: root.gatewayCaption()
                visible: text !== ""
                color: root.quietStateColor(root.gatewayCol ? root.gatewayCol.state : "blank")
                font.family: Style.font.family
                font.pixelSize: root.uiFontBody
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                Layout.alignment: Qt.AlignHCenter
              }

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
              Layout.minimumWidth: Style.space(64)
              Layout.maximumWidth: Style.space(64)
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
                text: root.tr("Gateway", "Шлюз")
                color: root.tint(Commons.Color.popups.text, 0.88)
                font.family: Style.font.family
                font.pixelSize: root.uiFontSubtitle
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
              }

            }

            ColumnLayout {
              visible: root.netCol !== null
              Layout.fillWidth: !root.networkHasBoth
              Layout.preferredWidth: root.networkHasBoth ? root.networkLinkWidth : -1
              Layout.minimumWidth: root.networkHasBoth ? root.networkLinkWidth : -1
              Layout.maximumWidth: root.networkHasBoth ? root.networkLinkWidth : Number.POSITIVE_INFINITY
              Layout.alignment: Qt.AlignVCenter
              spacing: Style.space(2)

              Text {
                text: root.networkCaption()
                visible: text !== ""
                color: root.quietStateColor(root.netCol ? root.netCol.state : "blank")
                font.family: Style.font.family
                font.pixelSize: root.uiFontBody
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                Layout.alignment: Qt.AlignHCenter
              }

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
              Layout.minimumWidth: Style.space(64)
              Layout.maximumWidth: Style.space(64)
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
                text: root.tr("Internet", "Интернет")
                color: root.tint(Commons.Color.popups.text, 0.88)
                font.family: Style.font.family
                font.pixelSize: root.uiFontSubtitle
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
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
              text: root.tr("collecting ping history…", "собираем историю пингов…")
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBodySmall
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
              font.pixelSize: root.uiFontBodySmall
            }

            Item { Layout.fillWidth: true }

            Text {
              text: root.netLegend()
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBodySmall
              horizontalAlignment: Text.AlignRight
              elide: Text.ElideRight
              Layout.maximumWidth: root.contentWidth * 0.68
            }
          }

          // ---------------------------------------------------- other metrics
          Text {
            visible: root.otherRows.length > 0
            text: root.tr("OTHER", "ПРОЧЕЕ")
            color: root.mutedText
            font.family: Style.font.family
            font.pixelSize: root.uiFontBody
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
                    font.pixelSize: root.uiFontBodySmall
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    text: root.valueText(otherMetric.modelData)
                    color: otherMetric.ink
                    font.family: Style.font.family
                    font.pixelSize: root.uiFontSubtitle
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
              ? root.tr("lmon could not be installed automatically.\nCheck the connection, then click Retry.", "Не удалось установить lmon автоматически.\nПроверьте соединение и нажмите «Повторить».")
              : (root.error !== "" ? "lmon: " + root.error : root.tr("lmon: waiting for sample", "lmon: ждём замер"))
            color: root.error !== "" ? root.critColor : root.idleColor
            font.family: Style.font.family
            font.pixelSize: root.uiFontBody
            wrapMode: Text.Wrap
          }

          // ---------------------------------------------------------- footer
          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.spacing.controlHeight
            spacing: Style.space(8)
            Layout.topMargin: Style.space(5)

            Text {
              text: root.tr("Esc · close", "Esc · закрыть")
              color: root.faintText
              font.family: Style.font.family
              font.pixelSize: root.uiFontBodySmall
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
                text: root.missingBinary ? root.tr("Retry →", "Повторить →") : "lmon →"
                color: root.okColor
                font.family: Style.font.family
                font.pixelSize: root.uiFontBody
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
