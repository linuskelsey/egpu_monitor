import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Bar widget: GPU icon + temperature (tier-coloured). Click for the full panel.
// Hides itself while no eGPU is connected. Works with or without the Omahub:
// the same View is also offered as a hub card (Card.qml).
BarWidget {
  id: root
  moduleName: "io.github.linuskelsey.egpu-monitor"

  Backend { id: data; active: root.popupOpen; settings: root.settings }
  HubConfig { id: hub; pluginId: "io.github.linuskelsey.egpu-monitor" }

  property bool popupOpen: false
  function close() { popupOpen = false }

  readonly property bool shown: data.present && !hub.hiddenByHub
  visible: shown
  implicitWidth: shown ? row.implicitWidth + Style.space(14) : 0
  implicitHeight: barSize

  readonly property color barForegroundColor: root.bar ? root.bar.barForeground : "white"
  // Tiers come from the card's own limits (or the user's overrides): see Backend.qml.
  readonly property color tempColor: data.tempC < 0
    ? barForegroundColor : data.tierColor(data.tempC, data.tempTiers, barForegroundColor)

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(5)

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "󰢮"
      color: root.barForegroundColor
      font.family: root.bar ? root.bar.fontFamily : "monospace"
      font.pixelSize: Style.font.body
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: data.tempC >= 0
      textFormat: Text.PlainText
      text: Math.round(data.tempC) + "°"
      color: root.tempColor
      font.family: root.bar ? root.bar.fontFamily : "monospace"
      font.pixelSize: Style.font.body
    }
  }

  // The bar only shows a tooltip for a widget that reports `tooltipHovered`.
  readonly property bool tooltipHovered: visible && mouse.containsMouse

  MouseArea {
    id: mouse
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    onClicked: root.popupOpen = !root.popupOpen
    onEntered: if (root.bar) root.bar.showTooltip(root, "eGPU " + Math.round(data.busy) + "% · "
                                                  + Math.round(data.tempC) + " °C")
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }

  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(popupView.implicitHeight)

    View {
      id: popupView
      anchors.fill: parent
      backend: data
      fg: root.bar ? root.bar.foreground : Commons.Color.popups.text
      bg: root.bar ? root.bar.background : Commons.Color.popups.background
      ff: root.bar ? root.bar.fontFamily : Style.font.family
    }
  }
}
