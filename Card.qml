import QtQuick
import qs.Commons

// Omahub card: eGPU hardware monitor (load, VRAM, clocks, temperature, fan, link).
// Reads sysfs through Backend.qml; `hubOpen` only speeds sampling up.
Item {
  id: card

  property real hubWidth: 300
  property bool hubOpen: false

  implicitHeight: view.implicitHeight

  // Tier overrides live on the bar widget's entry in shell.json (read-only here).
  ShellSettings { id: shellSettings; pluginId: "io.github.linuskelsey.egpu-monitor" }
  Backend { id: data; active: card.hubOpen; settings: shellSettings.settings }

  View {
    id: view
    width: parent.width
    height: implicitHeight
    backend: data
    compact: true
    fg: Color.popups.text
    bg: Color.popups.background
    ff: Style.font.menuFamily
  }
}
