import QtQuick
import Quickshell
import Quickshell.Io

// Read-only view of one bar entry's settings in shell.json, so the Omahub card
// (which has no bar widget of its own) sees the widget's saved tier overrides.
// Never writes.
Item {
  id: root
  visible: false

  property string pluginId: ""
  property var settings: ({})

  readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/shell.json"

  function parse(content) {
    var found = ({})
    try {
      var layout = JSON.parse(String(content || "")).bar.layout
      for (var section in layout) {
        var entries = layout[section] || []
        for (var i = 0; i < entries.length; i++)
          if (entries[i] && entries[i].id === root.pluginId) found = entries[i]
      }
    } catch (e) {
      found = ({})
    }
    root.settings = found
  }

  FileView {
    path: root.path
    watchChanges: true
    printErrors: false
    onLoaded: root.parse(text())
    onFileChanged: reload()
  }
}
