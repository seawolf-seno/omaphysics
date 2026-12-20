import QtQuick
import qs.Commons
import qs.Commons as Commons

// One row you can open: glyph, title, a dim second line, and something on
// the right (a level, a count, a check). `current` is the keyboard cursor.
Item {
  id: row
  property string glyph: ""
  property string title: ""
  property string detail: ""
  property string trailing: ""
  property color trailingColor: Commons.Color.popups.text
  property real progress: -1
  property bool current: false
  property bool done: false
  property bool emphasis: false
  signal activated()
  signal hoveredRow()

  readonly property color fg: Commons.Color.popups.text
  width: parent ? parent.width : 0
  implicitHeight: Math.max(Style.space(emphasis ? 52 : 38), content.implicitHeight + Style.space(emphasis ? 18 : 12))

  Rectangle {
    anchors.fill: parent
    radius: Style.cornerRadius
    color: row.current || mouse.containsMouse ? Style.hoverFillFor(row.fg, Commons.Color.accent) : "transparent"
    border.width: row.emphasis ? Math.max(1, Style.space(1)) : 0
    border.color: Qt.rgba(row.fg.r, row.fg.g, row.fg.b, 0.18)
  }

  Row {
    id: content
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.leftMargin: Style.space(10)
    anchors.rightMargin: Style.space(10)
    spacing: Style.space(12)

    Text {
      id: glyphText
      width: Style.space(22)
      anchors.verticalCenter: parent.verticalCenter
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: row.done ? "\u{F05E0}" : row.glyph
      color: row.done ? Commons.Color.accent : (row.current ? Style.hoverStateColor(row.fg, Commons.Color.accent) : row.fg)
      font.family: Style.font.family
      font.pixelSize: row.emphasis ? Style.font.iconLarge : Style.font.icon
    }

    Column {
      width: content.width - glyphText.width - trailingText.width - content.spacing * 2
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)

      Plain {
        width: parent.width
        text: row.title
        font.pixelSize: row.emphasis ? Style.font.title : Style.font.body
        font.bold: row.emphasis
        elide: Text.ElideRight
        wrapMode: Text.NoWrap
      }
      Plain {
        width: parent.width
        visible: row.detail !== ""
        text: row.detail
        dim: true
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideRight
        wrapMode: Text.NoWrap
      }
      Rectangle {
        visible: row.progress >= 0
        width: parent.width
        height: Style.space(3)
        radius: height / 2
        color: Qt.rgba(row.fg.r, row.fg.g, row.fg.b, 0.12)
        Rectangle {
          width: parent.width * Math.max(0, Math.min(1, row.progress))
          height: parent.height
          radius: parent.radius
          color: Style.selectedStateColor(row.fg, Commons.Color.accent)
          Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
        }
      }
    }

    Plain {
      id: trailingText
      anchors.verticalCenter: parent.verticalCenter
      text: row.trailing
      color: row.trailingColor
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.NoWrap
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: row.activated()
    onContainsMouseChanged: if (containsMouse) row.hoveredRow()
  }
}
