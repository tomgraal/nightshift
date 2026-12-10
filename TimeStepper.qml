import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// A time of day, moved a quarter of an hour at a time with − and +, or the
// wheel over it.
Row {
  id: root

  property int minutes: 0
  property int step: 15
  property color foreground: Commons.Color.popups.text

  signal edited(int minutes)

  spacing: Style.space(4)

  // Not "move": a Row already has a move transition by that name.
  function stepBy(direction) {
    var next = (Math.round(root.minutes / root.step) * root.step + direction * root.step + 1440) % 1440
    root.edited(next)
  }

  Button {
    text: "−"
    bordered: true
    foreground: root.foreground
    onClicked: root.stepBy(-1)
  }

  Text {
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(56)
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    text: Model.formatTime(root.minutes)
    color: root.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.bold: true

    WheelHandler {
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: function(event) { root.stepBy(event.angleDelta.y > 0 ? 1 : -1) }
    }
  }

  Button {
    text: "+"
    bordered: true
    foreground: root.foreground
    onClicked: root.stepBy(1)
  }
}
