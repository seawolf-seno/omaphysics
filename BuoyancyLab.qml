import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Buoyancy lab: a 20 cm cube on a spring scale, lowered steadily into a
// tank (Sims.cubeAt). Arrows for weight, buoyant force and the scale's
// pull; the displaced water is drawn as a column beside the tank, its
// weight equal to FB. Below, FB and the scale reading against time: FB
// climbs only while the cube is going under, then stays flat however deep.
SimFrame {
  id: lab

  property real rhoObj: num(params.rhoObj, 2500)
  property real rhoFluid: num(params.rhoFluid, 1000)

  readonly property var cb: Sims.cube(rhoObj, rhoFluid)
  readonly property var now: Sims.cubeAt(cb, t)
  readonly property real fmax: Plot.niceCeil(Math.max(cb.W, rhoFluid * Sims.G * cb.V) * 1.05)

  function newtons(v) { return fmt(v, 1) + " N" }

  icon: "\u{F01A7}"
  duration: num(params.duration, 8)
  sliders: [
    { key: "rhoObj", label: "sim.buoy.rhoObj", min: 200, max: 3000, step: 100, unit: "kg/m\u00B3", decimals: 0 },
    { key: "rhoFluid", label: "sim.buoy.rhoFluid", min: 800, max: 1300, step: 50, unit: "kg/m\u00B3", decimals: 0 }
  ]
  readout: tr("sim.buoy.readout").arg(fmt(Math.max(0, now.bottom) * 100, 0)).arg(newtons(cb.W)).arg(newtons(now.fb)).arg(newtons(now.scale))

  function repaint() { view2d.requestPaint(); graph.requestPaint() }
  onTChanged: repaint()
  onCbChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Canvas {
    id: view2d
    width: lab.sceneWidth
    height: Style.space(270)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var c = lab.plotColors, n = lab.now, cb = lab.cb
      ctx.font = lab.canvasFont
      var ppm = Style.space(220)
      var surface = Style.space(110), tankX = width * 0.18, tankW = width * 0.4, tankBottom = height - 6
      var side = Sims.CUBE * ppm, cx = tankX + tankW / 2
      // water
      ctx.fillStyle = Qt.rgba(lab.blue.r, lab.blue.g, lab.blue.b, 0.18)
      ctx.fillRect(tankX, surface, tankW, tankBottom - surface)
      ctx.strokeStyle = c.dim; ctx.lineWidth = 1.5
      ctx.beginPath(); ctx.moveTo(tankX, surface - Style.space(30)); ctx.lineTo(tankX, tankBottom); ctx.lineTo(tankX + tankW, tankBottom); ctx.lineTo(tankX + tankW, surface - Style.space(30)); ctx.stroke()
      ctx.strokeStyle = lab.blue; ctx.lineWidth = 1
      ctx.beginPath(); ctx.moveTo(tankX, surface + 0.5); ctx.lineTo(tankX + tankW, surface + 0.5); ctx.stroke()
      // cube
      var bottomY = surface + n.bottom * ppm
      var topY = bottomY - side
      ctx.fillStyle = c.faint; ctx.fillRect(cx - side / 2, topY, side, side)
      ctx.strokeStyle = c.fg; ctx.strokeRect(cx - side / 2 + 0.5, topY + 0.5, side - 1, side - 1)
      // string and scale from the hand above
      var handY = surface + n.hand * ppm - side
      var scaleY = Style.space(8)
      ctx.strokeStyle = c.dim
      ctx.beginPath(); ctx.moveTo(cx, scaleY + Style.space(28))
      if (n.slack) { ctx.quadraticCurveTo(cx + 14, (scaleY + Style.space(28) + topY) / 2, cx, topY) } else ctx.lineTo(cx, topY)
      ctx.stroke()
      ctx.fillStyle = c.fg; ctx.fillRect(cx - Style.space(26), scaleY, Style.space(52), Style.space(26))
      ctx.fillStyle = lab.bg; ctx.textAlign = "center"
      ctx.fillText(lab.newtons(n.scale), cx, scaleY + Style.space(13) + lab.fontPx / 2 - 1)
      // forces on the cube, one scale
      var k = Style.space(80) / lab.fmax, mid = topY + side / 2
      Plot.arrow(ctx, cx - 10, mid, cx - 10, mid + cb.W * k, c.fg, 2)
      ctx.fillStyle = c.fg; ctx.textAlign = "right"; ctx.fillText("W", cx - 16, mid + cb.W * k)
      if (n.fb > 0.05) { Plot.arrow(ctx, cx + 10, bottomY, cx + 10, bottomY - n.fb * k, lab.blue, 2.5); ctx.fillStyle = lab.blue; ctx.textAlign = "left"; ctx.fillText("FB", cx + 16, bottomY - n.fb * k + lab.fontPx) }
      if (n.scale > 0.05) { Plot.arrow(ctx, cx, topY, cx, topY - n.scale * k, lab.amber, 2.5) }
      // displaced water, beside the tank, as its own column
      var colX = tankX + tankW + Style.space(40), colW = side
      ctx.textAlign = "left"; ctx.fillStyle = c.dim
      ctx.fillText(lab.tr("sim.buoy.displaced"), colX, surface - Style.space(14))
      ctx.strokeStyle = c.grid; ctx.strokeRect(colX + 0.5, surface + 0.5, colW, side)
      var dispH = n.sub * ppm
      ctx.fillStyle = Qt.rgba(lab.blue.r, lab.blue.g, lab.blue.b, 0.45)
      ctx.fillRect(colX, surface + side - dispH, colW, dispH)
      ctx.fillStyle = c.fg
      ctx.fillText(lab.tr("sim.buoy.weighs").arg(lab.newtons(n.fb)), colX, surface + side + lab.fontPx + 6)
      ctx.fillStyle = c.dim
      ctx.fillText(lab.tr(n.slack ? "sim.buoy.floating" : (n.sub >= Sims.CUBE - 1e-9 ? "sim.buoy.under" : (n.sub > 0 ? "sim.buoy.goingIn" : "sim.buoy.above"))), colX, surface + side + 2 * lab.fontPx + 12)
    }
  }

  Canvas {
    id: graph
    width: lab.sceneWidth
    height: Style.space(120)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var cb = lab.cb
      Plot.graph(ctx, { x: 0, y: 0, w: width, h: height - lab.fontPx - Style.space(8) }, {
        lo: 0, hi: lab.fmax, tmax: lab.duration, t: lab.t, label: lab.tr("sim.buoy.axis"), timeLabel: "t (s)",
        font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors,
        series: [
          { fn: function() { return cb.W }, color: lab.plotColors.dim },
          { fn: function(tt) { return Sims.cubeAt(cb, tt).fb }, color: lab.blue },
          { fn: function(tt) { return Sims.cubeAt(cb, tt).scale }, color: lab.amber }
        ]
      })
    }
  }
}
