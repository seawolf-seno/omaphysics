import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Plot.js" as Plot

// A small sketch of a graph's shape, for prediction choices: a time axis
// through the middle and one curve from Plot.shape(name).
Canvas {
  id: mini
  property string shape: ""
  property color color: Commons.Color.popups.text
  readonly property color fg: Commons.Color.popups.text

  onShapeChanged: requestPaint()
  onColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    var pad = 4, w = width - 2 * pad, h = height - 2 * pad
    ctx.strokeStyle = Qt.rgba(fg.r, fg.g, fg.b, 0.3)
    ctx.lineWidth = 1
    ctx.beginPath(); ctx.moveTo(pad, pad); ctx.lineTo(pad, pad + h); ctx.stroke()
    ctx.setLineDash([3, 3])
    ctx.beginPath(); ctx.moveTo(pad, pad + h / 2); ctx.lineTo(pad + w, pad + h / 2); ctx.stroke()
    ctx.setLineDash([])
    ctx.strokeStyle = color
    ctx.lineWidth = 2
    ctx.beginPath()
    for (var i = 0; i <= 48; i++) {
      var u = i / 48
      var X = pad + u * w, Y = pad + h / 2 - Plot.shape(shape, u) * h / 2
      if (i) ctx.lineTo(X, Y); else ctx.moveTo(X, Y)
    }
    ctx.stroke()
    // where the motion starts
    ctx.fillStyle = color
    ctx.beginPath(); ctx.arc(pad, pad + h / 2 - Plot.shape(shape, 0) * h / 2, 3.5, 0, 2 * Math.PI); ctx.fill()
  }
}
