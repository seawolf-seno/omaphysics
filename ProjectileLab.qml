import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Projectile lab: a ball launched from a ledge, no air resistance. The
// scene is drawn to scale (one metre is the same length both ways), with a
// dot every quarter second, the velocity split into vx and vy arrows, and
// two "shadow" dots: one on the ground (the horizontal motion alone, steady)
// and one up the side (the vertical motion alone, like a ball thrown
// straight up). Below, y, vx and vy against time; vx and vy share a scale.
SimFrame {
  id: lab

  property real speed: num(params.v0, 15)
  property real angle: num(params.angle, 45)
  property real ledge: num(params.h0, 0)

  readonly property var p: Sims.projectile(speed, angle, ledge)
  readonly property color cx: blue
  readonly property color cy: amber
  readonly property real vmax: Math.max(1, Math.abs(p.vx), Math.abs(p.vy0), Math.abs(p.vy0 - Sims.G * p.tFlight))

  function at(tt) { return Sims.projectileAt(p, Math.min(tt, p.tFlight)) }

  icon: "\u{F0806}"
  duration: Math.max(0.3, p.tFlight)
  sliders: [
    { key: "speed", label: "sim.projectile.speed", min: 0, max: 30, step: 1, unit: "m/s", decimals: 0 },
    { key: "angle", label: "sim.projectile.angle", min: 0, max: 90, step: 5, unit: "°", decimals: 0 },
    { key: "ledge", label: "sim.projectile.height", min: 0, max: 20, step: 1, unit: "m", decimals: 0 }
  ]
  readout: {
    var s = at(t)
    return tr("sim.projectile.readout").arg(fmt(Math.min(t, p.tFlight))).arg(fmt(s.x)).arg(fmt(s.y)).arg(fmt(s.vx)).arg(fmt(s.vy))
  }

  function repaint() { view2d.requestPaint(); graphs.requestPaint() }
  onTChanged: repaint()
  onPChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Canvas {
    id: view2d
    width: lab.sceneWidth
    height: Style.space(190)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var c = lab.plotColors, p = lab.p
      var padL = Style.space(40), padR = Style.space(12), padT = Style.space(16), padB = Style.space(22)
      var xmax = Math.max(4, p.range * 1.06), ymax = Math.max(3, p.maxHeight * 1.12, p.h0 * 1.12)
      var sc = Math.min((width - padL - padR) / xmax, (height - padT - padB) / ymax)
      var ground = height - padB
      function X(x) { return padL + x * sc }
      function Y(y) { return ground - y * sc }
      ctx.font = lab.canvasFont

      // ground, ledge and a scale mark
      ctx.strokeStyle = c.grid; ctx.lineWidth = 1
      ctx.beginPath(); ctx.moveTo(0, ground + 0.5); ctx.lineTo(width, ground + 0.5); ctx.stroke()
      if (p.h0 > 0) { ctx.fillStyle = c.faint; ctx.fillRect(padL - Style.space(22), Y(p.h0), Style.space(22), p.h0 * sc) }
      var step = xmax > 60 ? 20 : xmax > 25 ? 10 : 5
      ctx.fillStyle = c.dim; ctx.textAlign = "center"
      for (var m = 0; m <= xmax; m += step) {
        ctx.beginPath(); ctx.moveTo(X(m), ground); ctx.lineTo(X(m), ground + 4); ctx.stroke()
        ctx.fillText(m + " m", X(m), ground + lab.fontPx + 6)
      }

      // whole path, faint
      ctx.strokeStyle = c.faint; ctx.setLineDash([4, 4])
      ctx.beginPath()
      for (var i = 0; i <= 80; i++) { var s0 = Sims.projectileAt(p, p.tFlight * i / 80); if (i) ctx.lineTo(X(s0.x), Y(s0.y)); else ctx.moveTo(X(s0.x), Y(s0.y)) }
      ctx.stroke(); ctx.setLineDash([])

      // a dot every 0.25 s so far
      var now = Math.min(lab.t, p.tFlight)
      ctx.fillStyle = c.dim
      for (var tt = 0; tt < now; tt += 0.25) { var sd = Sims.projectileAt(p, tt); ctx.beginPath(); ctx.arc(X(sd.x), Y(sd.y), 2, 0, 2 * Math.PI); ctx.fill() }

      var s = lab.at(lab.t)
      var bx = X(s.x), by = Y(s.y)
      // shadows: horizontal motion on the ground, vertical motion up the side
      var side = Style.space(14)
      ctx.strokeStyle = c.faint
      ctx.beginPath(); ctx.moveTo(side, ground); ctx.lineTo(side, padT); ctx.stroke()
      ctx.fillStyle = lab.cx; ctx.beginPath(); ctx.arc(bx, ground, 4, 0, 2 * Math.PI); ctx.fill()
      ctx.fillStyle = lab.cy; ctx.beginPath(); ctx.arc(side, by, 4, 0, 2 * Math.PI); ctx.fill()
      ctx.setLineDash([2, 3]); ctx.strokeStyle = c.faint
      ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx, ground); ctx.moveTo(bx, by); ctx.lineTo(side, by); ctx.stroke()
      ctx.setLineDash([])

      // the ball and its velocity
      var k = Style.space(54) / lab.vmax
      Plot.arrow(ctx, bx, by, bx + s.vx * k, by, lab.cx, 2)
      Plot.arrow(ctx, bx, by, bx, by - s.vy * k, lab.cy, 2)
      Plot.arrow(ctx, bx, by, bx + s.vx * k, by - s.vy * k, c.fg, 1.5)
      ctx.fillStyle = c.fg; ctx.beginPath(); ctx.arc(bx, by, Style.space(6), 0, 2 * Math.PI); ctx.fill()
      ctx.textAlign = "left"
      if (Math.abs(s.vx) > 0.2) { ctx.fillStyle = lab.cx; ctx.fillText("vx", bx + s.vx * k + 4, by + lab.fontPx / 2) }
      if (Math.abs(s.vy) > 0.2) { ctx.fillStyle = lab.cy; ctx.fillText("vy", bx + 5, by - s.vy * k + (s.vy > 0 ? 0 : lab.fontPx)) }
    }
  }

  Canvas {
    id: graphs
    width: lab.sceneWidth
    height: Style.space(110)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var gap = Style.space(12), w = (width - 2 * gap) / 3, h = height - lab.fontPx - Style.space(8)
      var p = lab.p, now = Math.min(lab.t, p.tFlight)
      var base = { tmax: Math.max(0.3, p.tFlight), t: now, font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors, timeLabel: "t (s)" }
      function opts(extra) { var o = {}; for (var a in base) o[a] = base[a]; for (var b in extra) o[b] = extra[b]; return o }
      Plot.graph(ctx, { x: 0, y: 0, w: w, h: h }, opts({ lo: 0, hi: Math.max(1, p.maxHeight * 1.1, p.h0 * 1.1), label: "y (m)",
        series: [{ fn: function(tt) { return lab.at(tt).y }, color: lab.fg }] }))
      Plot.graph(ctx, { x: w + gap, y: 0, w: w, h: h }, opts({ lo: -lab.vmax * 1.1, hi: lab.vmax * 1.1, label: "vx (m/s)",
        series: [{ fn: function(tt) { return lab.at(tt).vx }, color: lab.cx }] }))
      Plot.graph(ctx, { x: 2 * (w + gap), y: 0, w: w, h: h }, opts({ lo: -lab.vmax * 1.1, hi: lab.vmax * 1.1, label: "vy (m/s)",
        series: [{ fn: function(tt) { return lab.at(tt).vy }, color: lab.cy }] }))
    }
  }
}
