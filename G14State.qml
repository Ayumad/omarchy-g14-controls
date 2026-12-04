import QtQuick
import Quickshell
import Quickshell.Io

// One source of truth for the bar and the panel: the helper's status, live
// telemetry while the panel is open, fan curves on demand, and a serial queue
// for actions so quick clicks never race each other inside asusd.
Item {
  id: root
  visible: false

  property string helperPath: ""
  property bool telemetryActive: false
  property int statusIntervalMs: 10000

  property var status: ({})
  property var telemetry: ({})
  property var fans: ({ profile: "", fans: [] })
  property bool loaded: false

  property string busyAction: ""
  property string lastError: ""
  property var queue: []

  // Optimistic values shown between a click and the confirming refresh.
  property var pending: ({})

  signal actionFinished(string action, bool ok)

  readonly property string profile: pick("profile", status.profile || "")
  readonly property bool autoProfile: pick("auto", status.auto === true)
  readonly property string acProfile: pick("ac_profile", status.ac_profile || "")
  readonly property string batteryProfile: pick("battery_profile", status.battery_profile || "")
  readonly property bool onBattery: telemetry.on_battery !== undefined ? telemetry.on_battery === true : status.on_battery === true
  readonly property string gpuMode: status.gpu_mode || ""
  readonly property string gpuPending: pick("gpu_pending", status.gpu_pending || "")
  readonly property string gpuTarget: gpuPending || gpuMode
  readonly property string keyboard: pick("keyboard", status.keyboard || "")
  readonly property var aura: status.aura || ({})
  readonly property var slash: status.slash || ({ supported: false })
  readonly property string dgpuRuntime: telemetry.dgpu_runtime || status.dgpu_runtime || ""

  function pick(key, fallback) {
    return pending[key] !== undefined ? pending[key] : fallback
  }

  function setPending(key, value) {
    var next = Object.assign({}, pending)
    next[key] = value
    pending = next
  }

  function refresh() {
    if (!helperPath) return
    if (!statusProc.running) statusProc.running = true
    else statusAgain = true
  }
  property bool statusAgain: false

  function refreshTelemetry() {
    if (helperPath && !telemetryProc.running) telemetryProc.running = true
  }

  function loadFans(profileName) {
    if (!helperPath || fansProc.running) return
    fansProc.command = [helperPath, "fans", profileName || ""]
    fansProc.running = true
  }

  // args: helper arguments; optimistic: { key: value } to show immediately.
  function run(args, optimistic) {
    if (!helperPath || !args || args.length === 0) return
    if (optimistic) {
      var next = Object.assign({}, pending)
      for (var k in optimistic) next[k] = optimistic[k]
      pending = next
    }
    queue = queue.concat([args.map(String)])
    pump()
  }

  function pump() {
    if (actionProc.running || queue.length === 0) return
    var args = queue[0]
    queue = queue.slice(1)
    busyAction = args.join(" ")
    lastError = ""
    actionProc.command = [helperPath].concat(args)
    actionProc.running = true
  }

  function parse(text, fallback) {
    try { return JSON.parse(text) } catch (error) { return fallback }
  }

  Process {
    id: statusProc
    command: [root.helperPath, "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var value = root.parse(text, null)
        if (value && typeof value === "object") {
          root.status = value
          root.loaded = true
          // Fan curves change outside the panel too (asusd, other tools);
          // keep them current while it is open.
          if (root.telemetryActive) root.loadFans(value.profile)
          // A fresh read is the truth; drop optimism unless work is queued.
          if (!actionProc.running && root.queue.length === 0) root.pending = ({})
        }
      }
    }
    onExited: if (root.statusAgain) { root.statusAgain = false; Qt.callLater(root.refresh) }
  }

  Process {
    id: telemetryProc
    command: [root.helperPath, "telemetry"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var value = root.parse(text, null)
        if (value && typeof value === "object") root.telemetry = value
      }
    }
  }

  Process {
    id: fansProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var value = root.parse(text, null)
        if (value && value.fans) root.fans = value
      }
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { id: actionErr; waitForEnd: true }
    onExited: function(exitCode) {
      var action = root.busyAction
      var ok = exitCode === 0
      if (!ok) {
        var message = String(actionErr.text || "").trim().split("\n").pop() || "Action failed"
        root.lastError = message.replace(/^g14ctl:\s*/, "")
        root.pending = ({})
      }
      root.busyAction = ""
      root.actionFinished(action, ok)
      if (root.queue.length > 0) Qt.callLater(root.pump)
      else root.refresh()
    }
  }

  Timer {
    interval: Math.max(3000, root.statusIntervalMs)
    running: root.helperPath !== ""
    repeat: true
    onTriggered: root.refresh()
  }

  Timer {
    interval: 2000
    running: root.telemetryActive
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshTelemetry()
  }

  Timer {
    // Errors fade on their own; the panel keeps the last one long enough to read.
    interval: 6000
    running: root.lastError !== ""
    onTriggered: root.lastError = ""
  }

  Component.onCompleted: {
    refresh()
    refreshTelemetry()
  }
}
