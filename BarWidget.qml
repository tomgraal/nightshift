import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// The night light on a schedule: set times, or from sunset to sunrise in the
// time zone's place. This widget does the switching itself, at each start
// and end, through hyprctl; turning it on or off by hand holds until the
// next one. It never restarts hyprsunset (a restart drops its socket when
// two come close): ~/.config/hypr/hyprsunset.conf only gets the same times,
// for the start of the session.
//
// Left click opens the settings, right click turns the night light on or off now.
BarWidget {
  id: root
  moduleName: "vifluche.nightshift"
  // A single icon on any bar: across the whole width of a left or right bar
  // and one icon slot down it, or one icon slot along a top or bottom bar and
  // its whole height. The card opens on the side away from the bar's edge.
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Settings, from this widget's entry in shell.json.
  readonly property string mode: Model.normalizedMode(setting("mode", "manual"))
  readonly property string startText: String(setting("start", "21:00"))
  readonly property string endText: String(setting("end", "07:00"))
  readonly property int temperature: Model.clampTemperature(setting("temperature", 4000))

  // Where the sun is reckoned from: the time zone's own place.
  property string zone: ""
  property var place: null
  property date today: new Date()
  readonly property var sun: place
    ? Model.sunTimes(today.getFullYear(), today.getMonth(), today.getDate(), place.lat, place.lon,
                     -new Date(today.getFullYear(), today.getMonth(), today.getDate(), 12).getTimezoneOffset())
    : null
  readonly property var night: Model.nightWindow(mode, startText, endText, sun)
  readonly property string wantedConfig: mode === "sun" && !place ? "" : Model.hyprsunsetConfig(night, temperature)

  property bool popupOpen: false
  function close() { popupOpen = false }

  // One bar per monitor, one widget each: only the first one switches.
  function primary() {
    if (!bar || typeof bar.moduleWidgets !== "function") return true
    var widgets = bar.moduleWidgets(moduleName)
    return !widgets || widgets.length === 0 || widgets[0] === root
  }

  function persist(values) {
    var entry = { id: root.moduleName }
    for (const key in root.settings) if (key !== "id") entry[key] = root.settings[key]
    for (const k in values) entry[k] = values[k]
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  // State ----------------------------------------------------------------------

  // What hyprsunset applies now, read from it (Omarchy keeps its nightlight
  // service for its own widgets). Below 6000 K counts as on, as for Omarchy.
  property int currentTemperature: 0
  readonly property bool lightOn: currentTemperature > 0 && currentTemperature < 6000

  function readState() {
    if (!stateProbe.running) stateProbe.running = true
  }

  Process {
    id: stateProbe
    command: ["hyprctl", "hyprsunset", "temperature"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var match = /[0-9]+/.exec(text)
        if (!applier.running) root.currentTemperature = match ? Number(match[0]) : 0
      }
    }
  }

  // On at a warmth, or off (no tint at all). One command at a time, the last
  // asked winning, so a dragged slider or quick clicks never pile up; then
  // the state is read back, here and by Omarchy's own indicator.
  property string pendingCommand: ""

  function setLight(on, temperature) {
    var t = Model.clampTemperature(temperature === undefined ? root.temperature : temperature)
    root.currentTemperature = on ? t : 6500
    var command = "omarchy-runs-hyprsunset || { setsid uwsm-app -- hyprsunset >/dev/null 2>&1 & sleep 1; }; "
      + (on ? "hyprctl hyprsunset temperature " + t
            : "hyprctl hyprsunset temperature 6500 && hyprctl hyprsunset identity")
      + "; omarchy-shell nightlight refresh >/dev/null 2>&1; true"
    if (applier.running) {
      root.pendingCommand = command
      return
    }
    applier.command = ["bash", "-lc", command]
    applier.running = true
  }

  Process {
    id: applier
    onExited: {
      if (root.pendingCommand !== "") {
        applier.command = ["bash", "-lc", root.pendingCommand]
        root.pendingCommand = ""
        applier.running = true
        return
      }
      root.readState()
    }
  }

  // Schedule -------------------------------------------------------------------

  // Whether it is night by the schedule, as last acted on. The light is set
  // only when this changes (or the schedule does), so a light turned on or
  // off by hand stays so until the next switch. Checked every half minute,
  // which also catches up after a suspend.
  property var lastPhase: null

  function tick() {
    var now = new Date()
    if (now.toDateString() !== root.today.toDateString()) root.today = now
    if (!night || !primary()) {
      root.lastPhase = null
      return
    }
    var phase = Model.isNight(night, now.getHours() * 60 + now.getMinutes())
    if (phase === root.lastPhase) return
    root.lastPhase = phase
    root.setLight(phase)
  }

  Timer {
    interval: 30 * 1000
    repeat: true
    running: root.night !== null
    onTriggered: root.tick()
  }

  // A new schedule is applied at once.
  onModeChanged: { lastPhase = null; Qt.callLater(tick) }
  onStartTextChanged: { lastPhase = null; Qt.callLater(tick) }
  onEndTextChanged: { lastPhase = null; Qt.callLater(tick) }
  onPlaceChanged: Qt.callLater(tick)

  // The same times for hyprsunset when the session starts. Written only,
  // never followed by a restart. In manual mode a file this widget never
  // wrote is left alone.
  function writeConfig() {
    if (!primary() || !confFile.ready || wantedConfig === "") return
    var current = confFile.text()
    if (current === wantedConfig) return
    if (mode === "manual" && current.indexOf(Model.MARKER) !== 0) return
    confFile.setText(wantedConfig)
  }

  onWantedConfigChanged: Qt.callLater(writeConfig)

  FileView {
    id: confFile
    property bool ready: false
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/hyprsunset.conf"
    printErrors: false
    atomicWrites: true
    onLoaded: { ready = true; Qt.callLater(root.writeConfig) }
    onLoadFailed: { ready = true; Qt.callLater(root.writeConfig) }
  }

  function refresh() {
    root.today = new Date()
    if (!zoneProbe.running) zoneProbe.running = true
    readState()
  }

  Process {
    id: zoneProbe
    command: ["timedatectl", "show", "-p", "Timezone", "--value"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var zone = text.trim()
        if (zone === root.zone) return
        root.zone = zone
        root.place = Model.coordinatesForZone(zoneTable.text(), zone)
          || Model.coordinatesForZone(zoneTableOld.text(), zone)
      }
    }
  }

  FileView { id: zoneTable; path: "/usr/share/zoneinfo/zone1970.tab"; printErrors: false; blockLoading: true }
  FileView { id: zoneTableOld; path: "/usr/share/zoneinfo/zone.tab"; printErrors: false; blockLoading: true }

  // For keybindings: omarchy-shell vifluche.nightshift toggle (the card), light (on or off now).
  Commons.ShellIpc {
    target: "vifluche.nightshift"
    function toggle(): void { root.refresh(); root.popupOpen = !root.popupOpen }
    function open(): void { root.refresh(); root.popupOpen = true }
    function close(): void { root.popupOpen = false }
    function light(): void { root.setLight(!root.lightOn) }
  }

  Component.onCompleted: {
    refresh()
    Qt.callLater(tick)
  }

  readonly property string tooltip: {
    if (!night) return strings.t(lightOn ? "tooltip.on" : "tooltip.off")
    return lightOn ? strings.t("tooltip.onUntil").arg(Model.formatTime(night.end))
                   : strings.t("tooltip.offUntil").arg(Model.formatTime(night.start))
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰖔"
    active: root.lightOn
    tooltipText: root.tooltip
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.setLight(!root.lightOn)
      } else {
        root.refresh()
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(12)

      Item {
        width: parent.width
        height: Math.max(title.implicitHeight, toggle.implicitHeight)

        Text {
          id: title
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: strings.t("title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        ToggleSwitch {
          id: toggle
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          checked: root.lightOn
          foreground: Commons.Color.popups.text
          onToggled: {
            root.setLight(!root.lightOn)
          }
        }
      }

      ButtonGroup {
        options: [
          { value: "manual", label: strings.t("mode.manual") },
          { value: "schedule", label: strings.t("mode.schedule") },
          { value: "sun", label: strings.t("mode.sun") }
        ]
        value: root.mode
        foreground: Commons.Color.popups.text
        onChanged: function(value) { root.persist({ mode: value }) }
      }

      Text {
        visible: root.mode === "manual"
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: strings.t("manual.hint")
        color: Qt.darker(Commons.Color.popups.text, 1.3)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      Row {
        visible: root.mode === "schedule"
        spacing: Style.space(8)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: strings.t("schedule.from")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        TimeStepper {
          minutes: Model.parseTime(root.startText, 21 * 60)
          onEdited: function(minutes) { root.persist({ start: Model.formatTime(minutes) }) }
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: strings.t("schedule.to")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        TimeStepper {
          minutes: Model.parseTime(root.endText, 7 * 60)
          onEdited: function(minutes) { root.persist({ end: Model.formatTime(minutes) }) }
        }
      }

      Column {
        visible: root.mode === "sun"
        width: parent.width
        spacing: Style.space(4)

        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: {
            var where = Model.placeName(root.zone)
            if (!root.place) return strings.t("sun.unknown").arg(root.zone)
            if (!root.sun) return ""
            if (root.sun.polar === "day") return strings.t("sun.polarDay").arg(where)
            if (root.sun.polar === "night") return strings.t("sun.polarNight").arg(where)
            return strings.t("sun.times").arg(Model.formatTime(root.sun.sunset)).arg(Model.formatTime(root.sun.sunrise))
          }
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          visible: root.place !== null
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: strings.t("sun.place").arg(Model.placeName(root.zone)).arg(root.zone)
          color: Qt.darker(Commons.Color.popups.text, 1.3)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(2)

        Item {
          width: parent.width
          height: warmthLabel.implicitHeight

          Text {
            id: warmthLabel
            textFormat: Text.PlainText
            text: strings.t("warmth")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: strings.t("kelvin").arg(Commons.I18n.formatNumber(Model.clampTemperature(slider.liveValue)))
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }

        // Warmer to the left: fewer kelvins.
        PanelSlider {
          id: slider
          width: parent.width
          bar: root.bar
          minimum: 2500
          maximum: 5500
          integer: true
          // The screen's warmth while the light is on, the chosen one otherwise.
          value: root.lightOn ? Model.clampTemperature(root.currentTemperature) : root.temperature
          onMoved: function(value) { if (root.lightOn) root.setLight(true, value) }
          onReleased: function(value) {
            var t = Model.clampTemperature(value)
            root.persist({ temperature: t })
            if (root.lightOn) root.setLight(true, t)
          }
        }
      }
    }
  }
}
