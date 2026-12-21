import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Push lab: a 10 kg box on a floor, pushed with a steady force (Sims.box).
// The view follows the box over a marked floor; a live free-body diagram
// shows the push, friction, weight and normal force, and the net force
// under the floor. The point: velocity changes only when the net force is
// not zero; keeping a steady speed needs no net force at all.
SimFrame {
  id: lab

  property real push: num(params.F, 20)
  property real muK: num(params.muK, 0.2)
  property real v0: num(params.v0, 3)
  readonly property real mass: 10

  readonly property var b: Sims.box(push, mass, muK, v0)
  readonly property var now: Sims.boxAt(b, t)
  readonly property real fmax: Math.max(40, Plot.niceCeil(Math.max(push, b.fsMax) * 1.1))

  function newtons(v) { return fmt(v, 1) + " N" }

  icon: "\u{F0E47}"
  duration: num(params.duration, 6)
  sliders: [
    { key: "push", label: "sim.push.force", min: 0, max: 60, step: 0.2, unit: "N", decimals: 1 },
    { key: "muK", label: "sim.push.mu", min: 0, max: 0.5, step: 0.05, unit: "", decimals: 2 },
    { key: "v0", label: "sim.push.v0", min: 0, max: 5, step: 0.5, unit: "m/s", decimals: 1 }
  ]
  readout: tr("sim.push.readout").arg(fmt(t, 1)).arg(fmt(now.v)).arg(newtons(push)).arg(newtons(now.friction)).arg(newtons(push + now.friction)).arg(fmt(now.a))

  function repaint() { view2d.requestPaint(); graphs.requestPaint() }
  onTChanged: repaint()
  onBChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Plain {
    width: lab.sceneWidth
    dim: true
    font.pixelSize: Style.font.caption
    text: lab.tr("sim.push.limits").arg(lab.newtons(lab.b.fk)).arg(lab.fmt(lab.b.muS, 2)).arg(lab.newtons(lab.b.fsMax))
  }

  Canvas {
    id: view2d
    width: lab.sceneWidth
    height: Style.space(170)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var c = lab.plotColors, n = lab.now
      ctx.font = lab.canvasFont
      var floor = Style.space(110), cx = width / 2, ppm = Style.space(60)
      var bw = Style.space(64), bh = Style.space(46)
      // the floor, marked every metre, sliding past as the box moves
      ctx.strokeStyle = c.grid; ctx.lineWidth = 1
      ctx.beginPath(); ctx.moveTo(0, floor + 0.5); ctx.lineTo(width, floor + 0.5); ctx.stroke()
      ctx.fillStyle = c.dim; ctx.textAlign = "center"
      var first = Math.floor(n.x - cx / ppm), last = Math.ceil(n.x + cx / ppm)
      for (var m = first; m <= last; m++) {
        var X = cx + (m - n.x) * ppm
        ctx.beginPath(); ctx.moveTo(X, floor); ctx.lineTo(X, floor + 5); ctx.stroke()
        ctx.fillText(m + " m", X, floor + lab.fontPx + 7)
      }
      // the box
      ctx.fillStyle = c.faint
      ctx.fillRect(cx - bw / 2, floor - bh, bw, bh)
      ctx.strokeStyle = c.fg; ctx.strokeRect(cx - bw / 2 + 0.5, floor - bh + 0.5, bw - 1, bh - 1)
      ctx.fillStyle = c.fg; ctx.fillText("10 kg", cx, floor - bh + lab.fontPx + 4)
      // forces, one scale for all
      var k = Style.space(70) / lab.fmax
      var mid = floor - bh / 2
      function label(text, x, y, color) { ctx.fillStyle = color; ctx.fillText(text, x, y) }
      if (lab.push > 0) { Plot.arrow(ctx, cx + bw / 2, mid, cx + bw / 2 + lab.push * k, mid, lab.blue, 2.5); label(lab.tr("sim.push.pushLabel"), cx + bw / 2 + lab.push * k / 2, mid - 6, lab.blue) }
      if (Math.abs(n.friction) > 0.05) { Plot.arrow(ctx, cx - bw / 2, floor - 3, cx - bw / 2 + n.friction * k, floor - 3, lab.red, 2.5); label(lab.tr("sim.push.frictionLabel"), cx - bw / 2 + n.friction * k / 2, floor - 9, lab.red) }
      // weight and normal force: drawn short and dim, since they cancel
      var wLen = bh / 2 + Style.space(14)
      Plot.arrow(ctx, cx, floor - bh, cx, floor - bh - wLen, c.dim, 1.5)
      label("N", cx + 10, floor - bh - wLen + lab.fontPx, c.dim)
      Plot.arrow(ctx, cx, floor - bh / 2, cx, floor - 2, c.dim, 1.5)
      label("mg", cx + 14, floor - 6, c.dim)
      // the net force, under the floor
      var net = lab.push + n.friction
      var ny = floor + lab.fontPx + Style.space(26)
      if (Math.abs(net) > 0.05) Plot.arrow(ctx, cx, ny, cx + net * k, ny, lab.amber, 3)
      label(Math.abs(net) > 0.05 ? lab.tr("sim.push.net").arg(lab.newtons(net)) : lab.tr("sim.push.netZero"), cx, ny + lab.fontPx + 6, lab.amber)
      ctx.textAlign = "left"
    }
  }

  Canvas {
    id: graphs
    width: lab.sceneWidth
    height: Style.space(120)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var gap = Style.space(12), w = (width - gap) / 2, h = height - lab.fontPx - Style.space(8)
      var b = lab.b
      var vmax = Math.max(1, Math.abs(Sims.boxAt(b, lab.duration).v), b.v0)
      var common = { tmax: lab.duration, t: lab.t, font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors, timeLabel: "t (s)" }
      function o(extra) { var r = {}; for (var a in common) r[a] = common[a]; for (var q in extra) r[q] = extra[q]; return r }
      Plot.graph(ctx, { x: 0, y: 0, w: w, h: h }, o({ lo: 0, hi: vmax * 1.1, label: "v (m/s)",
        series: [{ fn: function(tt) { return Sims.boxAt(b, tt).v }, color: lab.blue }] }))
      Plot.graph(ctx, { x: w + gap, y: 0, w: w, h: h }, o({ lo: -lab.fmax, hi: lab.fmax, label: lab.tr("sim.push.forcesAxis"),
        series: [
          { fn: function() { return b.F }, color: lab.blue },
          { fn: function(tt) { return Sims.boxAt(b, tt).friction }, color: lab.red },
          { fn: function(tt) { return b.F + Sims.boxAt(b, tt).friction }, color: lab.amber }
        ] }))
    }
  }
}
