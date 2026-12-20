import QtQuick
import qs.Commons
import qs.Commons as Commons

// Lesson and question content. The HTML was written by tools/render.mjs at
// build time from escaped source, using only p, h3, lists, tables, b, i,
// sub, sup and code (test/render.test.mjs checks every string), so RichText
// here never sees markup it did not make. Never bind anything else to it.
Text {
  property string html: ""
  property bool dim: false
  textFormat: Text.RichText
  text: html
  color: dim ? Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.7) : Commons.Color.popups.text
  font.family: Style.font.family
  font.pixelSize: Style.font.body
  lineHeight: 1.15
  wrapMode: Text.Wrap
}
