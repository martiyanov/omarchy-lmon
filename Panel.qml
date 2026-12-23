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

  readonly property int panelWidth: Style.space(360)
  readonly property int panelPad: Style.spacing.popupPadding
  readonly property int contentWidth: root.panelWidth - root.panelPad * 2
  readonly property int segmentCount: 8
  readonly property int metricRowHeight: 31
  readonly property var percentIds: ({ C: true, M: true, S: true, U: true, I: true, P: true, B: true, F: true })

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
    return s
  }

  function stateColor(state) {
    if (state === "critical" || state === "no_reply") return Commons.Color.urgent
    if (state === "warning") return Commons.Color.warning
    if (state === "no_sensor" || state === "blank") return Commons.Color.muted
    return Commons.Color.accent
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
    if (root.criticalCount > 0) return "critical: " + root.criticalCount
    if (root.warningCount > 0) return "warnings: " + root.warningCount
    return "all good"
  }

  function summaryColor() {
    if (root.criticalCount > 0) return Commons.Color.urgent
    if (root.warningCount > 0) return Commons.Color.warning
    return Commons.Color.accent
  }

  function summaryGlyph() {
    if (root.criticalCount > 0) return "▲"
    if (root.warningCount > 0) return "◆"
    return "●"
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

        Column {
          id: contentColumn
          x: root.panelPad
          y: root.panelPad
          width: root.contentWidth
          spacing: 7

          Item {
            width: parent.width
            height: 19

            Text {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: "lmon"
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.letterSpacing: 1
            }

            Text {
              anchors.right: parent.right
              anchors.rightMargin: 22
              anchors.verticalCenter: parent.verticalCenter
              text: "system snapshot"
              color: root.tint(Commons.Color.popups.text, 0.52)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Text {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: "×"
              color: root.tint(Commons.Color.popups.text, 0.55)
              font.family: Style.font.family
              font.pixelSize: Style.font.title
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.close()
              }
            }
          }

          Rectangle {
            width: parent.width
            height: 1
            color: root.tint(Commons.Color.popups.text, 0.14)
          }

          RowLayout {
            visible: root.rows.length > 0
            width: parent.width
            height: 16
            spacing: 6

            Text {
              text: root.summaryGlyph()
              color: root.summaryColor()
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            Text {
              text: root.summaryText()
              color: root.summaryColor()
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            Item { Layout.fillWidth: true }
            Text {
              text: "current sample"
              color: root.tint(Commons.Color.popups.text, 0.42)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          Column {
            visible: root.rows.length > 0
            width: parent.width
            spacing: 1

            Repeater {
              model: root.rows

              delegate: Rectangle {
                id: metric
                required property var modelData
                readonly property string state: String(modelData.state || "blank")
                readonly property color stateCol: root.stateColor(metric.state)
                readonly property int filled: root.filledSegments(modelData)
                readonly property bool focused: root.isFocused(modelData)

                width: root.contentWidth
                height: root.metricRowHeight
                radius: 6
                color: focused ? root.tint(Commons.Color.accent, 0.10) : "transparent"
                border.width: focused ? 1 : 0
                border.color: root.tint(Commons.Color.accent, 0.55)

                RowLayout {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: 7
                  anchors.rightMargin: 7
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 7

                  Text {
                    Layout.preferredWidth: 9
                    Layout.alignment: Qt.AlignVCenter
                    text: root.stateGlyph(metric.state)
                    color: metric.stateCol
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    Layout.preferredWidth: 34
                    Layout.alignment: Qt.AlignVCenter
                    text: String(metric.modelData.head || metric.modelData.id || "")
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    elide: Text.ElideRight
                  }

                  RowLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Repeater {
                      model: root.segmentCount

                      delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 12
                        Layout.minimumWidth: 3
                        radius: 1
                        color: index < metric.filled
                          ? metric.stateCol
                          : root.tint(Commons.Color.foreground, 0.16)
                      }
                    }
                  }

                  Text {
                    Layout.preferredWidth: 40
                    Layout.alignment: Qt.AlignVCenter
                    horizontalAlignment: Text.AlignRight
                    text: root.valueText(metric.modelData)
                    color: root.tint(metric.stateCol, metric.state === "ok" ? 0.92 : 1.0)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }
                }
              }
            }
          }

          Text {
            visible: root.rows.length === 0
            width: parent.width
            text: root.missingBinary
              ? "lmon helper is unavailable.\nReinstall the plugin, then click again."
              : (root.error !== "" ? "lmon: " + root.error : "lmon: waiting for sample")
            color: root.error !== "" ? root.stateColor("critical") : Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
          }

          RowLayout {
            width: parent.width
            height: Style.spacing.controlHeight
            spacing: 8

            Text {
              text: "Esc · close"
              color: root.tint(Commons.Color.popups.text, 0.42)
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
              radius: Math.min(Style.cornerRadius, Style.space(6))
              color: root.tint(Commons.Color.accent, tuiHover.containsMouse ? 0.22 : 0.10)
              border.width: 1
              border.color: root.tint(Commons.Color.accent, 0.55)

              Text {
                id: tuiLabel
                anchors.centerIn: parent
                text: root.missingBinary ? "Install guide →" : "lmon →"
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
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
