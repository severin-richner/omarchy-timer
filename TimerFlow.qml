import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Ui

Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property string timerType: ""
  property int endTime: 0
  property int workSeconds: 0
  property int breakSeconds: 0
  property string durationInput: ""
  property string errorText: ""
  property int handledEndTime: 0

  readonly property bool active: timerType !== "" && endTime > 0
  readonly property string statePath: Quickshell.env("XDG_RUNTIME_DIR") + "/better-omarchy-active-timer"

  function open(payloadJson) {
    opened = true
    errorText = ""
    durationInput = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    opened = false
  }

  function dismiss() {
    close()
    if (shell && typeof shell.hide === "function")
      shell.hide((manifest && manifest.id) || "better.omarchy-timer")
  }

  function toggle() {
    opened ? dismiss() : open("{}")
  }

  function validateDuration(raw) {
    var input = String(raw || "").replace(/\s+/g, "")
    if (!input) return 0
    if (/^[0-9]+$/.test(input)) return parseInt(input, 10)
    var total = 0
    var rest = input
    while (rest.length > 0) {
      var match = rest.match(/^([0-9]+)([smh])/)
      if (!match) return 0
      var value = parseInt(match[1], 10)
      if (match[2] === "s") total += value
      else if (match[2] === "m") total += value * 60
      else total += value * 3600
      rest = rest.slice(match[0].length)
    }
    return total
  }

  function parseSpec(raw) {
    var parts = String(raw || "").replace(/\s+/g, "").split("/")
    var work = validateDuration(parts[0])
    if (work <= 0) return null
    if (parts.length === 1) return { type: "t", work: work, break: 0 }
    if (parts.length !== 2) return null
    var pause = validateDuration(parts[1])
    if (pause <= 0) return null
    return { type: "w", work: work, break: pause }
  }

  function persist() {
    if (!active) return
    stateFile.setText(timerType + " " + endTime + " " + workSeconds + " " + breakSeconds + "\n")
  }

  function persistClear() {
    stateFile.setText("")
  }

  function applyState(raw) {
    var parts = String(raw || "").trim().split(/\s+/)
    var until = parseInt(parts[1], 10)
    if (parts.length < 2 || "twb".indexOf(parts[0]) === -1 || isNaN(until)) {
      clearState()
      return
    }
    timerType = parts[0]
    endTime = until
    workSeconds = parseInt(parts[2], 10) || 0
    breakSeconds = parseInt(parts[3], 10) || 0
  }

  function clearState() {
    timerType = ""
    endTime = 0
    workSeconds = 0
    breakSeconds = 0
    handledEndTime = 0
  }

  function notify(title) {
    Quickshell.execDetached(["paplay", "/usr/share/sounds/freedesktop/stereo/complete.oga"])
    Quickshell.execDetached(["omarchy-notification-send", title])
  }

  function beginSegment(kind, duration) {
    timerType = kind
    endTime = Math.floor(Date.now() / 1000) + duration
    persist()
  }

  function start(spec) {
    var parsed = parseSpec(spec)
    if (!parsed) {
      errorText = "Use 15m or 25m/5m"
      return false
    }
    if (active) {
      errorText = "A timer is already active"
      return false
    }
    errorText = ""
    handledEndTime = 0
    workSeconds = parsed.work
    breakSeconds = parsed.break
    beginSegment(parsed.type, parsed.work)
    dismiss()
    return true
  }

  function finish() {
    if (!active || endTime === handledEndTime) return
    handledEndTime = endTime

    if (timerType === "t") {
      notify("Time is up!")
      clearState()
      persistClear()
      return
    }

    notify(timerType === "w" ? "Break time!" : "Time for work!")
    beginSegment(timerType === "w" ? "b" : "w", timerType === "w" ? breakSeconds : workSeconds)
  }

  function cancel() {
    clearState()
    persistClear()
    errorText = ""
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.applyState(text())
    onLoadFailed: root.clearState()
  }

  Timer {
    interval: 1000
    running: root.active
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (Math.floor(Date.now() / 1000) >= root.endTime) root.finish()
    }
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "better-omarchy-timer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: Color.menu.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      width: Math.min(Style.space(320), panel.width - Style.gapsOut * 2)
      height: Math.min(form.implicitHeight + Style.spacing.panelPadding * 2, panel.height - Style.gapsOut * 2)
      radius: Style.cornerRadius
      anchors.centerIn: parent
      color: Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Color.menu.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.panelPadding

      MouseArea {
        anchors.fill: parent
        onClicked: {}
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            if (root.durationInput) root.durationInput = ""
            else root.dismiss()
            event.accepted = true
          } else if (Util.editsFilter(event, root.durationInput)) {
            root.durationInput = Util.editedFilter(event, root.durationInput)
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.start(root.durationInput)
            event.accepted = true
          } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
            root.durationInput += event.text
            root.errorText = ""
            event.accepted = true
          }
        }
      }

      Column {
        id: form
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: card.contentLeftInset
        anchors.rightMargin: card.contentRightInset
        spacing: Style.space(10)

        Text {
          width: parent.width
          text: root.active ? "A timer is already running" : (root.durationInput || "15m or 25m/5m...")
          color: Color.menu.text
          opacity: root.active || root.durationInput ? 1 : 0.58
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.heading
          elide: Text.ElideRight
        }

        Text {
          width: parent.width
          visible: root.errorText !== ""
          text: root.errorText
          color: Color.urgent
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }
    }
  }
}
