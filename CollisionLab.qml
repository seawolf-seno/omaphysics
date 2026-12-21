import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Collision lab: two carts with spring bumpers on a level track
// (Sims.collisionRun). Live bars for each cart's momentum and the total,
// and for kinetic energy. Below, momentum against time and the force each
// cart feels: the two force curves are mirror images (Newton's third law),
// so the momentum changes cancel and the total stays flat.
SimFrame {
  id: lab

  property real m1: num(params.m1, 2)
  property real m2: num(params.m2, 1)
  property real v1: num(params.v1, 3)
  property real v2: num(params.v2, 0)
  property real bounce: num(params.e, 1)

  readonly property var run: Sims.collisionRun(m1, m2, v1, v2, bounce, duration)
  readonly property var now: Sims.sampleAt(run, t)
  readonly property real pmax: Plot.niceCeil(Math.max(1, Math.abs(m1 * v1) + Math.abs(m2 * v2)))
  readonly property real kmax: Plot.niceCeil(Math.max(0.5, 0.5 * m1 * v1 * v1 + 0.5 * m2 * v2 * v2))
  // the stretch of track the run uses, so a fast cart never leaves the view
  readonly property var span: {
    var lo = -1, hi = 1
    for (var i = 0; i < run.length; i++) { lo = Math.min(lo, run[i].x1 - 0.3); hi = Math.max(hi, run[i].x2 + 0.3) }
    return { lo: Math.floor(lo), hi: Math.ceil(hi) }
  }
  readonly property real fpeak: {
    var f = 1
    for (var i = 0; i < run.length; i++) f = Math.max(f, run[i].f)
    return f
  }

  icon: "\u{F0B61}"
  duration: num(params.duration, 1.4)
  sliders: [
    { key: "m1", label: "sim.collide.m1", min: 0.5, max: 4, step: 0.5, unit: "kg", decimals: 1 },
    { key: "m2", label: "sim.collide.m2", min: 0.5, max: 4, step: 0.5, unit: "kg", decimals: 1 },
    { key: "v1", label: "sim.collide.v1", min: -2, max: 4, step: 0.5, unit: "m/s", decimals: 1 },
    { key: "v2", label: "sim.collide.v2", min: -4, max: 2, step: 0.5, unit: "m/s", decimals: 1 },
    { key: "bounce", label: "sim.collide.e", min: 0, max: 1, step: 0.25, unit: "", decimals: 2 }
  ]
  readout: now ? tr("sim.collide.readout").arg(fmt(t)).arg(fmt(now.v1)).arg(fmt(now.v2)).arg(fmt(now.p1 + now.p2)).arg(fmt(now.k1 + now.k2)) : ""

  function repaint() { view2d.requestPaint(); bars.requestPaint(); graphs.requestPaint() }
  onTChanged: repaint()
  onRunChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Canvas {
    id: view2d
    width: lab.sceneWidth
    height: Style.space(110)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var c = lab.plotColors, n = lab.now
      if (!n) return
      ctx.font = lab.canvasFont
      var lo = lab.span.lo, hi = lab.span.hi, track = height - lab.fontPx - Style.space(12)
      function X(x) { return (x - lo) / (hi - lo) * width }
      ctx.strokeStyle = c.grid; ctx.lineWidth = 1
      ctx.beginPath(); ctx.moveTo(0, track + 0.5); ctx.lineTo(width, track + 0.5); ctx.stroke()
      ctx.fillStyle = c.dim; ctx.textAlign = "center"
      for (var m = lo + 1; m < hi; m++) ctx.fillText(m + " m", X(m), track + lab.fontPx + 6)
      var half = Sims.CART_W / 2, body = 0.25, bh = Style.space(30)
      function cart(x, color, label, faceRight) {
        var left = faceRight ? x - half : x + half - body
        ctx.fillStyle = color
        ctx.fillRect(X(left), track - bh - 6, X(left + body) - X(left), bh)
        ctx.fillStyle = c.fg
        ctx.beginPath(); ctx.arc(X(left) + 6, track - 3, 3, 0, 2 * Math.PI); ctx.arc(X(left + body) - 6, track - 3, 3, 0, 2 * Math.PI); ctx.fill()
        ctx.fillStyle = lab.bg
        ctx.fillText(label, (X(left) + X(left + body)) / 2, track - bh / 2 - 6 + lab.fontPx / 2)
      }
      cart(n.x1, lab.blue, "1", true)
      cart(n.x2, lab.amber, "2", false)
      // the bumper on cart 1's nose, squeezed while the carts touch
      var from = n.x1 - half + body, to = Math.min(n.x1 + half, n.x2 - half)
      if (to > from + 0.005) {
        ctx.strokeStyle = c.fg; ctx.lineWidth = 1.5
        var y = track - bh / 2 - 6, zig = 6
        ctx.beginPath(); ctx.moveTo(X(from), y)
        for (var i = 1; i <= zig; i++) ctx.lineTo(X(from + (to - from) * i / zig), y + (i === zig ? 0 : (i % 2 ? -6 : 6)))
        ctx.stroke()
      }
      // velocity arrows
      var k = Style.space(18)
      function varrow(x, v, color) { if (Math.abs(v) > 0.02) Plot.arrow(ctx, X(x), track - bh - 16, X(x) + v * k, track - bh - 16, color, 2) }
      varrow(n.x1, n.v1, lab.blue)
      varrow(n.x2, n.v2, lab.amber)
      if (n.stuck) { ctx.fillStyle = c.dim; ctx.fillText(lab.tr("sim.collide.stuck"), X((n.x1 + n.x2) / 2), track - bh - 26) }
      ctx.textAlign = "left"
    }
  }

  Canvas {
    id: bars
    width: lab.sceneWidth
    height: Style.space(130)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var n = lab.now
      if (!n) return
      var gap = Style.space(24), w = (width - gap) / 2
      var o = { c: lab.plotColors, font: lab.canvasFont, fontPx: lab.fontPx }
      ctx.font = lab.canvasFont; ctx.fillStyle = lab.plotColors.dim
      ctx.fillText(lab.tr("sim.collide.pAxis"), 0, lab.fontPx)
      ctx.fillText(lab.tr("sim.collide.kAxis"), w + gap, lab.fontPx)
      o.valueText = function(v) { return lab.fmt(v, 1) }
      Plot.signedBars(ctx, { x: 0, y: lab.fontPx + 2, w: w, h: height - lab.fontPx - 2 }, [
        { label: lab.tr("sim.collide.cart1"), value: n.p1, color: lab.blue },
        { label: lab.tr("sim.collide.cart2"), value: n.p2, color: lab.amber },
        { label: lab.tr("sim.energy.total"), value: n.p1 + n.p2, color: lab.fg }
      ], lab.pmax, o)
      Plot.bars(ctx, { x: w + gap, y: lab.fontPx + 2, w: w, h: height - lab.fontPx - 2 }, [
        { label: lab.tr("sim.collide.cart1"), value: n.k1, color: lab.blue },
        { label: lab.tr("sim.collide.cart2"), value: n.k2, color: lab.amber },
        { label: lab.tr("sim.energy.total"), value: n.k1 + n.k2, color: lab.fg }
      ], lab.kmax, o)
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
      var run = lab.run
      function f(fn) { return function(tt) { var s = Sims.sampleAt(run, tt); return s ? fn(s) : 0 } }
      var common = { tmax: lab.duration, t: lab.t, font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors, timeLabel: "t (s)" }
      function o(extra) { var r = {}; for (var a in common) r[a] = common[a]; for (var q in extra) r[q] = extra[q]; return r }
      Plot.graph(ctx, { x: 0, y: 0, w: w, h: h }, o({ lo: -lab.pmax, hi: lab.pmax, label: "p (kg\u00B7m/s)",
        series: [
          { fn: f(function(s) { return s.p1 + s.p2 }), color: lab.fg },
          { fn: f(function(s) { return s.p1 }), color: lab.blue },
          { fn: f(function(s) { return s.p2 }), color: lab.amber }
        ] }))
      Plot.graph(ctx, { x: w + gap, y: 0, w: w, h: h }, o({ lo: -lab.fpeak, hi: lab.fpeak, label: lab.tr("sim.collide.fAxis"),
        series: [
          { fn: f(function(s) { return -s.f }), color: lab.blue },
          { fn: f(function(s) { return s.f }), color: lab.amber }
        ] }))
    }
  }
}
