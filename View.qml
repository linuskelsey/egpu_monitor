import QtQuick
import qs.Ui
import qs.Commons

// eGPU monitor panel. Pure UI over `backend` (Backend.qml).
Item {
  id: view

  required property var backend
  property color fg: Color.popups.text
  property color bg: Color.popups.background
  property string ff: Style.font.family
  property bool compact: false

  readonly property var b: backend
  readonly property color dim: Qt.darker(fg, 1.3)
  readonly property color track: Qt.rgba(fg.r, fg.g, fg.b, 0.14)
  // Temperature tiers: yellow from 75, orange from 80, red from 85 °C.
  readonly property color okColor: "#4cc38a"   // below the first tier
  function tempColorFor(c) {
    return c >= 85 ? "#e5484d" : c >= 80 ? "#f08a24" : c >= 75 ? "#f5c542" : okColor
  }
  // Fan tiers: yellow from 1000 rpm, orange from 1200, red from 1400.
  function fanColorFor(rpm) {
    return rpm >= 1400 ? "#e5484d" : rpm >= 1200 ? "#f08a24" : rpm >= 1000 ? "#f5c542" : okColor
  }
  readonly property color tempColor: tempColorFor(b.tempC)
  readonly property color fanColor: fanColorFor(b.fanRpm)

  implicitHeight: column.implicitHeight

  function gb(bytes) { return (bytes / 1073741824).toFixed(1) }
  function pct(v) { return Math.round(v) + "%" }

  // A labelled value row with an optional fill bar underneath.
  component Meter: Item {
    id: meter
    property string label: ""
    property string value: ""
    property real fraction: -1
    property color tint: Color.accent
    property color valueColor: view.fg
    width: parent ? parent.width : 0
    implicitHeight: meterColumn.implicitHeight

    Column {
      id: meterColumn
      width: parent.width
      spacing: Style.space(3)

      Item {
        width: parent.width
        height: Math.max(labelText.implicitHeight, valueText.implicitHeight)
        Text {
          id: labelText
          text: meter.label
          color: view.dim
          font.family: view.ff
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          id: valueText
          anchors.right: parent.right
          text: meter.value
          color: meter.valueColor
          font.family: view.ff
          font.pixelSize: Style.font.bodySmall
        }
      }

      Rectangle {
        visible: meter.fraction >= 0
        width: parent.width
        height: Style.space(4)
        radius: height / 2
        color: view.track
        Rectangle {
          width: parent.width * Math.max(0, Math.min(1, meter.fraction))
          height: parent.height
          radius: parent.radius
          color: meter.tint
          Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }
      }
    }
  }

  // A bar graph over the last `slots` samples. Values scale between minValue and maxValue.
  component Graph: Row {
    id: graph
    property var values: []
    property real minValue: 0
    property real maxValue: 100
    property color tint: Color.accent
    // Optional: a function(value) -> color, so each bar takes the colour of its own sample.
    property var colorFn: null
    property int slots: view.b.historyLength
    readonly property real barWidth: (width - spacing * (slots - 1)) / slots
    width: parent ? parent.width : 0
    height: Style.space(26)
    spacing: Style.space(1)

    Repeater {
      model: graph.slots
      Item {
        width: graph.barWidth
        height: graph.height
        readonly property int idx: index - (graph.slots - graph.values.length)
        readonly property real v: idx >= 0 ? graph.values[idx] : -1
        Rectangle {
          visible: parent.v >= 0
          anchors.bottom: parent.bottom
          width: parent.width
          height: Math.max(1, parent.height * Math.max(0, Math.min(1, (parent.v - graph.minValue) / Math.max(1, graph.maxValue - graph.minValue))))
          radius: 1
          color: graph.colorFn ? graph.colorFn(parent.v) : graph.tint
          opacity: 0.85
        }
      }
    }
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(10)

    // ── Absent state ──────────────────────────────────────────────
    Text {
      visible: view.b.sampled && !view.b.present
      width: parent.width
      wrapMode: Text.WordWrap
      text: view.b.tbName !== ""
        ? view.b.tbName + " is connected but not authorized or not bound to amdgpu."
        : "No eGPU connected."
      color: view.dim
      font.family: view.ff
      font.pixelSize: Style.font.bodySmall
    }

    // ── VRAM ──────────────────────────────────────────────────────
    Meter {
      visible: view.b.present && view.b.vramTotal > 0
      label: "VRAM"
      value: view.gb(view.b.vramUsed) + " / " + view.gb(view.b.vramTotal) + " GB"
      fraction: view.b.vramTotal > 0 ? view.b.vramUsed / view.b.vramTotal : 0
      tint: view.b.vramUsed / Math.max(1, view.b.vramTotal) > 0.9 ? Color.warning : Color.accent
    }

    // ── GPU load: label plus bar graph, no horizontal bar ─────────
    Meter {
      visible: view.b.present
      label: "GPU"
      value: view.pct(view.b.busy)
    }

    Graph {
      visible: view.b.present
      values: view.b.history
    }

    // ── Clocks and memory controller, one line ────────────────────
    Text {
      visible: view.b.present && view.b.sclk > 0
      width: parent.width
      elide: Text.ElideRight
      text: "Core " + Math.round(view.b.sclk) + " MHz  ·  Mem " + Math.round(view.b.mclk)
        + " MHz  ·  MC " + view.pct(view.b.memBusy)
      color: view.dim
      font.family: view.ff
      font.pixelSize: Style.font.bodySmall
    }

    // ── Temperature ───────────────────────────────────────────────
    Meter {
      visible: view.b.present && view.b.tempC >= 0
      label: "Temperature"
      value: Math.round(view.b.tempC) + " °C"
      valueColor: view.tempColor
    }

    Graph {
      visible: view.b.present && view.b.tempC >= 0
      values: view.b.tempHistory
      minValue: 20
      maxValue: 100
      colorFn: view.tempColorFor
    }

    // ── Fan ───────────────────────────────────────────────────────
    Meter {
      visible: view.b.present && view.b.fanRpm >= 0
      label: "Fan"
      value: view.b.fanRpm + " rpm"
      valueColor: view.fanColor
    }

    Graph {
      visible: view.b.present && view.b.fanRpm >= 0
      values: view.b.fanHistory
      minValue: 0
      maxValue: 1600
      colorFn: view.fanColorFor
    }

    // ── Link ──────────────────────────────────────────────────────
    Meter {
      visible: view.b.present && view.b.linkSpeed !== ""
      label: view.b.tbName !== "" ? "Thunderbolt link" : "PCIe link"
      value: view.b.linkSpeed.replace(" PCIe", "") + " x" + view.b.linkWidth
    }
  }
}
