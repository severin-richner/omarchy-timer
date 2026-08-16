import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "better.omarchy-timer"

  property string timerType: ""
  property int endTime: 0
  property int secondsLeft: 0

  readonly property bool active: timerType !== "" && endTime > 0
  readonly property string statePath: Quickshell.env("XDG_RUNTIME_DIR") + "/better-omarchy-active-timer"
  readonly property var kinds: ({
    t: { icon: "󱎫", label: "Timer" },
    w: { icon: "󰃖", label: "Work" },
    b: { icon: "󰌪", label: "Break" }
  })
  readonly property var meta: kinds[timerType] || kinds.t
  readonly property bool compact: setting("compact", false) === true
  readonly property string statusText: meta.label + ": " + formatTime(secondsLeft) + " remaining"
  readonly property string labelText: compact ? meta.icon : meta.icon + " " + formatTime(secondsLeft)

  function pad2(n) {
    return n < 10 ? "0" + n : String(n)
  }

  function formatTime(secs) {
    var n = Math.max(0, secs)
    if (n >= 3600)
      return Math.floor(n / 3600) + ":" + pad2(Math.floor((n % 3600) / 60)) + ":" + pad2(n % 60)
    if (n >= 60)
      return Math.floor(n / 60) + ":" + pad2(n % 60)
    return "0:" + pad2(n)
  }

  function applyState(raw) {
    var parts = String(raw || "").trim().split(/\s+/)
    var until = parseInt(parts[1], 10)
    if (parts.length < 2 || !kinds[parts[0]] || isNaN(until)) {
      timerType = ""
      endTime = 0
      secondsLeft = 0
      return
    }
    timerType = parts[0]
    endTime = until
    secondsLeft = Math.max(0, until - Math.floor(Date.now() / 1000))
  }

  function cancel() {
    if (bar) bar.run("rm -f " + Util.shellQuote(statePath))
    applyState("")
  }

  function toggleCompact() {
    var entry = { id: root.moduleName, compact: !root.compact }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  visible: active
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  FileView {
    path: root.statePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.applyState(text())
    onLoadFailed: root.applyState("")
  }

  Timer {
    interval: 1000
    running: root.active
    repeat: true
    triggeredOnStart: true
    onTriggered: root.secondsLeft = Math.max(0, root.endTime - Math.floor(Date.now() / 1000))
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.labelText
    fontSize: Style.font.caption
    horizontalMargin: 6
    tooltipText: root.statusText + "\nLeft click to toggle countdown · Right click to cancel"
    onPressed: function(b) {
      if (b === Qt.RightButton) root.cancel()
      else if (b === Qt.LeftButton) root.toggleCompact()
    }
  }
}
