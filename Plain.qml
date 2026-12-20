import QtQuick
import qs.Commons
import qs.Commons as Commons

// Plain text in the popup's colors. Everything that is not lesson content
// goes through here, so no string is ever read as markup.
Text {
  property bool dim: false
  textFormat: Text.PlainText
  color: dim ? Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.62) : Commons.Color.popups.text
  font.family: Style.font.family
  font.pixelSize: Style.font.body
  wrapMode: Text.Wrap
}
