import QtQuick
import Quickshell
import Quickshell.Io

// Polls read-gpu.sh: every intervalMs while `active` (hub card open), every
// idleIntervalMs otherwise so the load history has no gap when the hub opens.
// Pure sysfs; slows to 10 s while no eGPU is present.
Item {
  id: root

  property bool active: false
  // The widget's entry in shell.json: optional tempYellow/Orange/Red and
  // fanYellow/Orange/Red overrides. 0 or missing means "derive from this card".
  property var settings: ({})
  property int intervalMs: 1500       // while the hub card is open
  property int idleIntervalMs: 5000   // hub closed: slow sampling keeps the history filled
  readonly property int historyLength: 40

  property bool sampled: false   // true once the first poll has returned
  property bool present: false
  property string pci: ""
  property real busy: 0
  property real memBusy: 0
  property real vramUsed: 0
  property real vramTotal: 0
  property real gttUsed: 0
  property real sclk: 0
  property real mclk: 0
  property real sclkMax: 0
  property real tempC: -1
  property real fanRpm: -1
  property real powerW: -1
  property real powerCapW: -1
  property string linkSpeed: ""
  property int linkWidth: 0
  property string linkMaxSpeed: ""
  property string tbName: ""
  property string tbAuth: ""
  property real tempCritC: -1      // hwmon temp1_crit, °C (-1 = not reported)
  property real fanMaxRpm: -1      // hwmon fan1_max (-1 = not reported)
  property var history: []
  property var tempHistory: []
  property var fanHistory: []

  function num(v, fallback) {
    var n = parseFloat(v)
    return isNaN(n) ? fallback : n
  }

  // Colour tiers. Defaults come from the hardware: the temperature tiers sit 33, 28
  // and 23 °C below the card's critical temperature, the fan tiers at 62.5%, 75% and
  // 87.5% of its maximum rpm. Cards that report neither get fixed fallbacks.
  // Each tier can be overridden in the widget settings.
  function tier(key, auto) {
    var v = parseFloat(settings ? settings[key] : 0)
    return v > 0 ? v : auto
  }
  readonly property var tempTiers: [
    tier("tempYellow", tempCritC > 0 ? tempCritC - 33 : 75),
    tier("tempOrange", tempCritC > 0 ? tempCritC - 28 : 80),
    tier("tempRed", tempCritC > 0 ? tempCritC - 23 : 85)
  ]
  readonly property var fanTiers: [
    tier("fanYellow", fanMaxRpm > 0 ? fanMaxRpm * 0.625 : 1000),
    tier("fanOrange", fanMaxRpm > 0 ? fanMaxRpm * 0.75 : 1200),
    tier("fanRed", fanMaxRpm > 0 ? fanMaxRpm * 0.875 : 1400)
  ]
  // Top of the graphs' scale.
  readonly property real tempScaleMax: tempCritC > 0 ? tempCritC : 100
  readonly property real fanScaleMax: fanMaxRpm > 0 ? fanMaxRpm : 1600

  function tierColor(v, tiers, ok) {
    return v >= tiers[2] ? "#e5484d" : v >= tiers[1] ? "#f08a24" : v >= tiers[0] ? "#f5c542" : ok
  }

  function pushed(list, value) {
    var h = list.slice(-(historyLength - 1))
    h.push(value)
    return h
  }

  function apply(text) {
    var kv = ({})
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      var at = lines[i].indexOf("=")
      if (at > 0) kv[lines[i].slice(0, at)] = lines[i].slice(at + 1).trim()
    }
    sampled = true
    present = kv.present === "1"
    tbName = kv.tbName || ""
    tbAuth = kv.tbAuth || ""
    if (!present) {
      history = []
      tempHistory = []
      fanHistory = []
      return
    }
    pci = kv.pci || ""
    busy = num(kv.busy, 0)
    memBusy = num(kv.membusy, 0)
    vramUsed = num(kv.vramUsed, 0)
    vramTotal = num(kv.vramTotal, 0)
    gttUsed = num(kv.gttUsed, 0)
    sclk = num(kv.sclk, 0)
    mclk = num(kv.mclk, 0)
    sclkMax = num(kv.sclkMax, 0)
    tempC = kv.temp ? num(kv.temp, 0) / 1000 : -1
    fanRpm = kv.fan ? num(kv.fan, -1) : -1
    tempCritC = kv.tempCrit ? num(kv.tempCrit, 0) / 1000 : -1
    fanMaxRpm = kv.fanMax ? num(kv.fanMax, -1) : -1
    powerW = kv.power ? num(kv.power, 0) / 1e6 : -1
    powerCapW = kv.powerCap ? num(kv.powerCap, 0) / 1e6 : -1
    linkSpeed = kv.linkSpeed || ""
    linkWidth = num(kv.linkWidth, 0)
    linkMaxSpeed = kv.linkMaxSpeed || ""
    history = pushed(history, busy)
    if (tempC >= 0) tempHistory = pushed(tempHistory, tempC)
    if (fanRpm >= 0) fanHistory = pushed(fanHistory, fanRpm)
  }

  Process {
    id: reader
    command: [decodeURIComponent(Qt.resolvedUrl("read-gpu.sh").toString().replace("file://", ""))]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.apply(text)
    }
  }

  function poll() {
    if (!reader.running) reader.running = true
  }

  Timer {
    interval: !root.sampled || root.present ? (root.active ? root.intervalMs : root.idleIntervalMs) : 10000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.poll()
  }
}
