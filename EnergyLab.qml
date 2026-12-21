import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Energy lab: a cart released from rest in a bowl-shaped track (Sims.cartRun).
// Beside it, live energy bars: kinetic, gravitational potential (zero at the
// bottom), thermal from friction, and the total. Below, the same four
// against time, with K + U dashed. Mass scales every bar but not the motion;
// friction moves energy from K + U into thermal and the total stays put.
SimFrame {
  id: lab

  property real release: num(params.h, 4)
  property real mass: num(params.m, 2)
  property real mu: num(params.mu, 0)

  readonly property var run: Sims.cartRun(release, mass, mu, duration)
  readonly property real e0: mass * Sims.G * release
  readonly property color ck: blue
  readonly property color cu: amber
  readonly property color ct: red
  readonly property var now: Sims.cartAt(run, t)

  function joules(v) { return I18n.formatNumber(Math.round(v), 0) + " J" }

  icon: "\u{F140B}"
  duration: num(params.duration, 10)
  sliders: [
    { key: "release", label: "sim.energy.height", min: 1, max: 5, step: 0.5, unit: "m", decimals: 1 },
    { key: "mass", label: "sim.energy.mass", min: 1, max: 5, step: 0.5, unit: "kg", decimals: 1 },
    { key: "mu", label: "sim.energy.friction", min: 0, max: 0.3, step: 0.05, unit: "", decimals: 2 }
  ]
  readout: now ? tr("sim.energy.readout").arg(fmt(t, 1)).arg(fmt(now.speed, 1)).arg(fmt(now.y, 2)).arg(joules(now.k)).arg(joules(now.u)).arg(joules(now.eth)) : ""

  function repaint() { track.requestPaint(); barChart.requestPaint(); graph.requestPaint() }
  onTChanged: repaint()
  onRunChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Row {
    width: lab.sceneWidth
    spacing: Style.space(12)

    Canvas {
      id: track
      width: Math.round(parent.width * 0.62)
      height: Style.space(180)
      onWidthChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var c = lab.plotColors
        var pad = Style.space(14)
        var sc = Math.min((width - 2 * pad) / Sims.TRACK_L, (height - 2 * pad - lab.fontPx) / (Sims.TRACK_H * 1.05))
        var ox = (width - Sims.TRACK_L * sc) / 2, ground = height - pad - lab.fontPx
        function X(x) { return ox + x * sc }
        function Y(y) { return ground - y * sc }
        ctx.font = lab.canvasFont

        // release height and the zero of U
        ctx.strokeStyle = c.grid; ctx.lineWidth = 1; ctx.setLineDash([4, 4])
        ctx.beginPath(); ctx.moveTo(X(0), Y(lab.release)); ctx.lineTo(X(Sims.TRACK_L), Y(lab.release)); ctx.stroke()
        ctx.setLineDash([])
        ctx.fillStyle = c.dim; ctx.textAlign = "center"
        ctx.fillText(lab.tr("sim.energy.start").arg(lab.fmt(lab.release, 1)), X(Sims.TRACK_L / 2), Y(lab.release) - 5)
        ctx.fillText(lab.tr("sim.energy.zero"), X(Sims.TRACK_L / 2), ground + lab.fontPx + 4)

        // the track
        ctx.strokeStyle = c.fg; ctx.lineWidth = 3
        ctx.beginPath()
        for (var i = 0; i <= 80; i++) { var x = Sims.TRACK_L * i / 80; if (i) ctx.lineTo(X(x), Y(Sims.trackY(x))); else ctx.moveTo(X(x), Y(Sims.trackY(x))) }
        ctx.stroke()

        // the cart, tilted to the track, with its speed arrow along it
        var s = lab.now
        if (!s) return
        var ang = Math.atan(Sims.trackSlope(s.x))
        var cw = Style.space(26), ch = Style.space(14)
        ctx.save()
        ctx.translate(X(s.x), Y(s.y))
        ctx.rotate(-ang)
        ctx.fillStyle = lab.ck
        ctx.fillRect(-cw / 2, -ch - 4, cw, ch)
        ctx.fillStyle = c.fg
        ctx.beginPath(); ctx.arc(-cw / 3, -3, 3, 0, 2 * Math.PI); ctx.arc(cw / 3, -3, 3, 0, 2 * Math.PI); ctx.fill()
        ctx.restore()
        var prev = Sims.cartAt(lab.run, Math.max(0, lab.t - 1 / 60))
        var dir = s.x >= prev.x ? 1 : -1
        if (s.speed > 0.05) {
          var len = s.speed / Math.sqrt(2 * Sims.G * Sims.TRACK_H) * Style.space(60)
          var ux = Math.cos(ang) * dir, uy = Math.sin(ang) * dir
          var bx = X(s.x) - Math.sin(ang) * Style.space(26), by = Y(s.y) - Math.cos(ang) * Style.space(26)
          Plot.arrow(ctx, bx, by, bx + ux * len, by - uy * len, lab.ck, 2)
        }
      }
    }

    Canvas {
      id: barChart
      width: parent.width - track.width - parent.spacing
      height: track.height
      onWidthChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var s = lab.now
        if (!s) return
        Plot.bars(ctx, { x: 0, y: 0, w: width, h: height }, [
          { label: lab.tr("sim.energy.k"), value: s.k, color: lab.ck },
          { label: lab.tr("sim.energy.u"), value: s.u, color: lab.cu },
          { label: lab.tr("sim.energy.thermal"), value: s.eth, color: lab.ct },
          { label: lab.tr("sim.energy.total"), value: s.total, color: lab.fg }
        ], lab.e0, { c: lab.plotColors, font: lab.canvasFont, fontPx: lab.fontPx, valueText: lab.joules })
      }
    }
  }

  Canvas {
    id: graph
    width: lab.sceneWidth
    height: Style.space(130)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      function f(key) { return function(tt) { var s = Sims.cartAt(lab.run, tt); return s ? s[key] : 0 } }
      Plot.graph(ctx, { x: 0, y: 0, w: width, h: height - lab.fontPx - Style.space(8) }, {
        lo: 0, hi: lab.e0 * 1.04, tmax: lab.duration, t: lab.t, label: "E (J)", timeLabel: "t (s)",
        font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors,
        series: [
          { fn: f("total"), color: lab.fg },
          { fn: f("mech"), color: lab.fg, dash: true },
          { fn: f("u"), color: lab.cu },
          { fn: f("eth"), color: lab.ct },
          { fn: f("k"), color: lab.ck }
        ]
      })
    }
  }

  Flow {
    width: lab.sceneWidth
    spacing: Style.space(14)
    Repeater {
      model: [
        { key: "sim.energy.k", color: lab.ck, dash: false },
        { key: "sim.energy.u", color: lab.cu, dash: false },
        { key: "sim.energy.thermal", color: lab.ct, dash: false },
        { key: "sim.energy.mech", color: lab.fg, dash: true },
        { key: "sim.energy.total", color: lab.fg, dash: false }
      ]
      Row {
        id: legendItem
        required property var modelData
        spacing: Style.space(6)
        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)
          Repeater {
            model: legendItem.modelData.dash ? 3 : 1
            Rectangle { width: legendItem.modelData.dash ? Style.space(4) : Style.space(16); height: Style.space(3); color: legendItem.modelData.color }
          }
        }
        Plain { text: lab.tr(legendItem.modelData.key); font.pixelSize: Style.font.caption; wrapMode: Text.NoWrap }
      }
    }
  }
}
