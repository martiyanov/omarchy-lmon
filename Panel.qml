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
  property string columns: "NGCLMTUS"
  property string focusId: ""

  readonly property int panelWidth: Style.space(376)
  readonly property int panelPad: Style.spacing.popupPadding
  readonly property int contentWidth: root.panelWidth - root.panelPad * 2
  readonly property int segmentCount: 8
  readonly property int tileGap: Style.space(8)
  readonly property int tileHeight: Style.space(76)
  readonly property var percentIds: ({ C: true, M: true, S: true, U: true, I: true, P: true, B: true, F: true })

  // Semantic state colours. The popup surface comes from the active theme,
  // so pick brighter tones for a dark surface and deep tones for a light one.
  // Keep this independent from the theme accent: accent varies by theme and
  // is not a reliable "good / warning / critical" signal.
  readonly property bool lightSurface: luminanceOf(Commons.Color.popups.background) > 0.5
  readonly property color okColor: root.lightSurface ? "#00462f" : "#55e08b"
  readonly property color warnColor: root.lightSurface ? "#673900" : "#ffc857"
  readonly property color critColor: root.lightSurface ? "#861227" : "#ff5c73"
  readonly property color idleColor: root.lightSurface ? "#40535a" : "#93a1aa"
  readonly property color stateInk: root.lightSurface ? "#f5fbf7" : "#08110c"

  function luminanceOf(c) {
    if (!c) return 0.5
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
  }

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

  readonly property int warningCount: {
    var n = 0
    for (var i = 0; i < rows.length; i++) {
      if (String(rows[i].state || "blank") === "warning") n++
    }
    return n
  }

  readonly property int criticalCount: {
    var n = 0
    for (var i = 0; i < rows.length; i++) {
      var s = String(rows[i].state || "blank")
      if (s === "critical" || s === "no_reply") n++
    }
    return n
  }

  readonly property int okCount: {
    var n = 0
    for (var i = 0; i < rows.length; i++) {
      if (String(rows[i].state || "blank") === "ok") n++
    }
    return n
  }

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

  // Plain-language names keep the popup readable beyond the one-letter
  // column codes (which are still accepted anywhere in the configuration).
  function labelText(col) {
    var id = String(col.id || "").toUpperCase()
    if (id === "N") return "Internet"
    if (id === "G") return "Gateway"
    if (id === "C") return "CPU"
    if (id === "L") return "Run queue"
    if (id === "M") return "Memory"
    if (id === "T") return "Temperature"
    if (id === "U") return "Disk"
    if (id === "S") return "Swap"
    if (id === "I") return "I/O wait"
    if (id === "P") return "GPU"
    if (id === "B") return "Battery"
    if (id === "F") return "Fan"
    if (id === "H") return "GPU temp"
    if (id === "A") return "Disk latency"
    if (id === "K") return "Disk busy"
    return String(col.head || col.id || "metric")
  }

  function hintText(col) {
    var id = String(col.id || "").toUpperCase()
    if (id === "N" || id === "G") return "latency"
    if (id === "C" || id === "P") return "usage"
    if (id === "L") return "waiting"
    if (id === "M" || id === "U" || id === "S") return "used"
    if (id === "T") return "CPU"
    if (id === "I") return "CPU"
    if (id === "B") return "charge"
    if (id === "F") return "speed"
    if (id === "H") return "temperature"
    if (id === "A") return "average"
    if (id === "K") return "time"
    return ""
  }

  function stateColor(state) {
    if (state === "critical" || state === "no_reply") return root.critColor
    if (state === "warning") return root.warnColor
    if (state === "no_sensor" || state === "blank") return root.idleColor
    return root.okColor
  }

  function stateText(state) {
    if (state === "critical" || state === "no_reply") return "ALERT"
    if (state === "warning") return "WARN"
    if (state === "no_sensor" || state === "blank") return "N/A"
    return "OK"
  }

  function stateGlyph(state) {
    if (state === "critical" || state === "no_reply") return "▲"
    if (state === "warning") return "◆"
    if (state === "no_sensor" || state === "blank") return "○"
    return "●"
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
    if (state === "critical") return 1
    if (state === "warning") return 0.66
    return 0.33
  }

  function filledSegments(col) {
    return Math.max(0, Math.min(root.segmentCount, Math.round(gaugeFraction(col) * root.segmentCount)))
  }

  function tint(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, alpha)
  }

  function isFocused(col) {
    return root.focusId !== "" && String(col.id || "").toUpperCase() === root.focusId
  }

  function summaryText() {
    if (root.criticalCount > 0) return "Needs attention"
    if (root.warningCount > 0) return "Worth checking"
    return "All good"
  }

  function summaryDetail() {
    if (root.rows.length === 0) return ""
    if (root.criticalCount === 0 && root.warningCount === 0 && root.okCount === root.rows.length) {
      return root.rows.length === 1 ? "1 indicator OK" : root.rows.length + " indicators OK"
    }
    var parts = []
    if (root.criticalCount > 0) parts.push(root.criticalCount + " critical")
    if (root.warningCount > 0) parts.push(root.warningCount + (root.warningCount === 1 ? " warning" : " warnings"))
    if (root.okCount > 0) parts.push(root.okCount + " OK")
    var missing = root.rows.length - root.criticalCount - root.warningCount - root.okCount
    if (missing > 0) parts.push(missing + " N/A")
    return parts.join(" · ")
  }

  function summaryColor() {
    if (root.criticalCount > 0) return root.critColor
    if (root.warningCount > 0) return root.warnColor
    return root.okColor
  }

  function summaryGlyph() {
    if (root.criticalCount > 0) return "▲"
    if (root.warningCount > 0) return "◆"
    return "●"
  }

  function sampledAt() {
    var raw = root.payload && root.payload.time
    if (!raw) return ""
    var d = new Date(String(raw))
    if (isNaN(d.getTime())) return ""
    return "sampled " + Qt.formatTime(d, "HH:mm")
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

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    bar: root.bar
    owner: root.hostWidget || root
    open: root.opened
    contentWidth: popup.fittedContentWidth(root.panelWidth)
    contentHeight: popup.fittedContentHeight(popup.loadedContentHeight)
    focusTarget: popup.loadedContent

    content: Component {
      Item {
        id: body
        implicitWidth: root.panelWidth
        implicitHeight: contentColumn.implicitHeight + root.panelPad * 2
        focus: true

        Keys.onEscapePressed: root.close()
        Keys.onReturnPressed: root.openTerminal()

        ColumnLayout {
          id: contentColumn
          x: root.panelPad
          y: root.panelPad
          width: root.contentWidth
          spacing: Style.space(8)

          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(24)
            spacing: Style.space(6)

            Rectangle {
              Layout.preferredWidth: Style.space(7)
              Layout.preferredHeight: Style.space(7)
              Layout.alignment: Qt.AlignVCenter
              radius: width / 2
              color: root.rows.length > 0 ? root.summaryColor() : root.idleColor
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
              color: root.tint(Commons.Color.popups.text, 0.46)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.capitalization: Font.AllUppercase
              Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            Text {
              text: root.sampledAt()
              color: root.tint(Commons.Color.popups.text, 0.46)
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

          Rectangle {
            visible: root.rows.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(60)
            radius: Style.space(12)
            color: root.tint(root.summaryColor(), 0.16)
            border.width: 1
            border.color: root.tint(root.summaryColor(), 0.36)

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              spacing: Style.space(10)

              Rectangle {
                Layout.preferredWidth: Style.space(36)
                Layout.preferredHeight: Style.space(36)
                Layout.alignment: Qt.AlignVCenter
                radius: width / 2
                color: root.summaryColor()

                Text {
                  anchors.centerIn: parent
                  text: root.summaryGlyph()
                  color: root.stateInk
                  font.family: Style.font.family
                  font.pixelSize: Style.font.title
                  font.bold: true
                }
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                  text: root.summaryText()
                  color: root.summaryColor()
                  font.family: Style.font.family
                  font.pixelSize: Style.font.heading
                  font.bold: true
                }

                Text {
                  text: root.summaryDetail()
                  color: root.tint(Commons.Color.popups.text, 0.64)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
              }
            }
          }

          Flow {
            id: grid
            visible: root.rows.length > 0
            Layout.fillWidth: true
            spacing: root.tileGap

            Repeater {
              model: root.rows

              delegate: Rectangle {
                id: metric
                required property var modelData
                readonly property string state: String(modelData.state || "blank")
                readonly property color stateCol: root.stateColor(metric.state)
                readonly property int filled: root.filledSegments(modelData)
                readonly property bool focused: root.isFocused(modelData)

                width: (root.contentWidth - root.tileGap) / 2
                height: root.tileHeight
                radius: Style.space(10)
                color: root.tint(metric.stateCol,
                  metric.state === "warning" ? 0.16
                    : (metric.state === "critical" || metric.state === "no_reply") ? 0.18
                      : (metric.state === "no_sensor" || metric.state === "blank") ? 0.04 : 0.09)
                border.width: metric.focused ? 2 : 1
                border.color: root.tint(metric.stateCol, metric.focused ? 0.9 : 0.3)

                ColumnLayout {
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(9)
                  anchors.rightMargin: Style.space(9)
                  anchors.topMargin: Style.space(7)
                  anchors.bottomMargin: Style.space(8)
                  spacing: Style.space(2)

                  RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Style.space(17)
                    spacing: Style.space(5)

                    Rectangle {
                      Layout.preferredWidth: Style.space(5)
                      Layout.preferredHeight: Style.space(5)
                      Layout.alignment: Qt.AlignVCenter
                      radius: width / 2
                      color: metric.stateCol
                    }

                    Text {
                      text: root.labelText(metric.modelData)
                      color: Commons.Color.popups.text
                      font.family: Style.font.family
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                      Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                      text: root.hintText(metric.modelData)
                      color: root.tint(Commons.Color.popups.text, 0.44)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      elide: Text.ElideRight
                      Layout.fillWidth: true
                      Layout.alignment: Qt.AlignVCenter
                    }

                    Rectangle {
                      Layout.preferredWidth: badgeLabel.implicitWidth + Style.space(10)
                      Layout.preferredHeight: Style.space(16)
                      Layout.alignment: Qt.AlignVCenter
                      radius: height / 2
                      color: metric.stateCol

                      Text {
                        id: badgeLabel
                        anchors.centerIn: parent
                        text: root.stateText(metric.state)
                        color: root.stateInk
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                        font.bold: true
                      }
                    }
                  }

                  Text {
                    text: root.valueText(metric.modelData)
                    color: metric.stateCol
                    font.family: Style.font.family
                    font.pixelSize: Style.font.display
                    font.bold: true
                    font.letterSpacing: -0.5
                    lineHeight: 1.0
                    Layout.fillWidth: true
                  }

                  RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Style.space(10)
                    spacing: Style.space(2)

                    Repeater {
                      model: root.segmentCount

                      delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Style.space(10)
                        Layout.minimumWidth: 2
                        radius: 2
                        color: index < metric.filled
                          ? metric.stateCol
                          : root.tint(Commons.Color.popups.text, 0.13)
                      }
                    }
                  }
                }
              }
            }
          }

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

          RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.spacing.controlHeight
            spacing: Style.space(8)

            Text {
              text: "Esc · close"
              color: root.tint(Commons.Color.popups.text, 0.46)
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
