import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "better.omarchy-timer"

  property bool opened: false
  property string timerType: ""
  property int endTime: 0
  property int workSeconds: 0
  property int breakSeconds: 0
  property int secondsLeft: 0
  property string durationInput: ""
  property string errorText: ""
  property int handledEndTime: 0

  readonly property bool active: timerType !== "" && endTime > 0
  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color overlayForeground: Color.menu.text
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR")
  readonly property string statePath: {
    var dir = String(runtimeDir || "").replace(/\/+$/, "")
    return dir ? dir + "/better-omarchy-active-timer" : ""
  }
  readonly property var kinds: ({
    t: { icon: "󱎫", label: "Timer" },
    w: { icon: "󰃖", label: "Work" },
    b: { icon: "󰤄", label: "Break" }
  })
  readonly property var meta: kinds[timerType] || kinds.t
  readonly property string statusText: active
    ? meta.label + ": " + formatTime(secondsLeft) + " remaining"
    : ""
  readonly property string labelText: active ? meta.icon + " " + formatTime(secondsLeft) : ""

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
    var input = String(raw || "").replace(/\s+/g, "")
    if (!input) return null
    var parts = input.split("/")
    var work = validateDuration(parts[0])
    if (work <= 0) return null
    if (parts.length === 1)
      return { type: "t", work: work, break: 0 }
    if (parts.length !== 2) return null
    var pause = validateDuration(parts[1])
    if (pause <= 0) return null
    return { type: "w", work: work, break: pause }
  }

  function parseState(raw) {
    var text = String(raw || "").replace(/^\s+|\s+$/g, "")
    if (!text) return null
    var parts = text.split(/\s+/)
    if (parts.length < 2 || !kinds[parts[0]]) return null
    var until = parseInt(parts[1], 10)
    if (isNaN(until)) return null
    return {
      type: parts[0],
      endTime: until,
      work: parseInt(parts[2], 10) || 0,
      break: parseInt(parts[3], 10) || 0
    }
  }

  function isLeader() {
    if (!bar) return true
    return bar.moduleWidgets(moduleName)[0] === root
  }

  function persist() {
    if (!statePath) return
    if (!active) {
      stateFile.setText("")
      return
    }
    stateFile.setText(timerType + " " + endTime + " " + workSeconds + " " + breakSeconds + "\n")
  }

  function applyState(raw) {
    var parsed = parseState(raw)
    if (!parsed) {
      clearState()
      return
    }
    timerType = parsed.type
    endTime = parsed.endTime
    workSeconds = parsed.work
    breakSeconds = parsed.break
    tick()
  }

  function clearState() {
    timerType = ""
    endTime = 0
    workSeconds = 0
    breakSeconds = 0
    secondsLeft = 0
    handledEndTime = 0
  }

  function tick() {
    secondsLeft = active ? Math.max(0, endTime - Math.floor(Date.now() / 1000)) : 0
  }

  function notify(title) {
    if (!bar) return
    bar.run("paplay /usr/share/sounds/freedesktop/stereo/complete.oga")
    bar.run("omarchy-notification-send " + Util.shellQuote(title))
  }

  function beginSegment(kind, duration) {
    timerType = kind
    endTime = Math.floor(Date.now() / 1000) + duration
    tick()
    persist()
  }

  function startFromSpec(raw) {
    var spec = parseSpec(raw)
    if (!spec) {
      errorText = "Use 15m or 25m/5m"
      return false
    }
    if (active) {
      errorText = "A timer is already active"
      return false
    }
    errorText = ""
    handledEndTime = 0
    workSeconds = spec.work
    breakSeconds = spec.break
    beginSegment(spec.type, spec.work)
    close()
    return true
  }

  function submit() {
    startFromSpec(durationInput)
  }

  function finish() {
    if (!isLeader() || !active || endTime === handledEndTime) return
    handledEndTime = endTime

    if (timerType === "t") {
      notify("Time is up!")
      clearState()
      persist()
      return
    }

    if (timerType === "w") {
      notify("Break time!")
      beginSegment("b", breakSeconds)
      return
    }

    notify("Time for work!")
    beginSegment("w", workSeconds)
  }

  function cancel() {
    clearState()
    persist()
    errorText = ""
    close()
  }

  function open() {
    opened = true
    errorText = ""
    durationInput = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    opened = false
  }

  function toggle() {
    opened ? close() : open()
  }

  // Hidden on the bar unless a timer is running. Stay mapped while the
  // overlay is open so the layer-shell window can take keyboard focus.
  visible: active || opened
  implicitWidth: active ? button.implicitWidth : 0
  implicitHeight: active ? button.implicitHeight : 0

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
      root.tick()
      if (root.secondsLeft <= 0) root.finish()
    }
  }

  IpcHandler {
    target: "better.omarchy-timer"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function cancel(): void { root.cancel() }
    function start(spec: string): void { root.startFromSpec(spec) }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    visible: root.active
    text: root.labelText
    fontSize: Style.font.caption
    horizontalMargin: 6
    tooltipText: root.statusText + "\nClick to cancel"
    onPressed: root.cancel()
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
      onClicked: root.close()
    }

    BorderSurface {
      id: card
      width: Math.min(Style.space(320), panel.width - Style.gapsOut * 2)
      height: form.implicitHeight + Style.spacing.panelPadding * 2
      radius: Style.cornerRadius
      anchors.centerIn: parent
      color: Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Color.menu.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.panelPadding

      MouseArea {
        anchors.fill: parent
        onClicked: keyCatcher.forceActiveFocus()
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            if (root.durationInput) root.durationInput = ""
            else root.close()
            event.accepted = true
          } else if (Util.editsFilter(event, root.durationInput)) {
            root.durationInput = Util.editedFilter(event, root.durationInput)
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.submit()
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
          text: "Better Omarchy Timer"
          color: root.overlayForeground
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Text {
          width: parent.width
          visible: root.active
          text: root.statusText
          color: Qt.darker(root.overlayForeground, 1.3)
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        Text {
          width: parent.width
          visible: !root.active
          text: root.durationInput || "15m or 25m/5m..."
          color: root.overlayForeground
          opacity: root.durationInput ? 1 : 0.58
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
