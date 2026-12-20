import QtQuick
import qs.Commons
import qs.Commons as Commons

// Four small bars for a mastery level: developing, approaching, proficient,
// mastered. A skill due for review shows its bars in the warning color.
Row {
  id: meter
  property string level: "not_started"
  property bool review: false
  readonly property int filled: ["not_started", "developing", "approaching", "proficient", "mastered"].indexOf(level)
  readonly property color fg: Commons.Color.popups.text
  spacing: Style.space(2)

  Repeater {
    model: 4
    Rectangle {
      required property int index
      width: Style.space(6)
      height: Style.space(10)
      radius: Math.min(Style.cornerRadius, width / 2)
      anchors.verticalCenter: parent ? parent.verticalCenter : undefined
      color: index < meter.filled
        ? (meter.review ? Commons.Color.warning : Style.selectedStateColor(meter.fg, Commons.Color.accent))
        : Qt.rgba(meter.fg.r, meter.fg.g, meter.fg.b, 0.15)
    }
  }
}
