import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Spring lab: a block on an ideal horizontal spring, pulled to x = +A and
// let go (Sims.spring). Velocity and acceleration arrows ride on the block;
// bars show kinetic and spring energy trading places. Below, x, v and a are
// stacked on one time axis with a shared cursor, so the quarter-cycle shift
// between them lines up by eye.
SimFrame {
  id: lab

  property real amp: num(params.A, 0.2)
  property real mass: num(params.m, 1)
  property real stiffness: num(params.k, 40)

  readonly property var s: Sims.spring(amp, mass, stiffness)
  readonly property var now: Sims.springAt(s, t)
  readonly property color cv: blue
  readonly property color ca: red
  readonly property color cu: amber

  function joules(v) { return I18n.formatNumber(Math.round(v * 100) / 100, 2) + " J" }

  icon: "\u{F095B}"
  duration: num(params.cycles, 3) * s.period
  sliders: [
    { key: "amp", label: "sim.spring.amplitude", min: 0.05, max: 0.3, step: 0.01, unit: "m", decimals: 2 },
    { key: "mass", label: "sim.spring.mass", min: 0.5, max: 4, step: 0.5, unit: "kg", decimals: 1 },
    { key: "stiffness", label: "sim.spring.k", min: 10, max: 100, step: 5, unit: "N/m", decimals: 0 }
  ]
  readout: tr("sim.spring.readout").arg(fmt(t)).arg(fmt(now.x)).arg(fmt(now.v)).arg(fmt(now.a)).arg(fmt(s.period))

  function repaint() { view2d.requestPaint(); barChart.requestPaint(); graphs.requestPaint() }
  onTChanged: repaint()
  onSChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Row {
    width: lab.sceneWidth
    spacing: Style.space(12)

    Canvas {
      id: view2d
      width: Math.round(parent.width * 0.66)
      height: Style.space(150)
      onWidthChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var c = lab.plotColors, s = lab.s, n = lab.now
        ctx.font = lab.canvasFont
        var wallX = Style.space(10), floor = height - lab.fontPx - Style.space(14)
        var bw = Style.space(40), bh = Style.space(34)
        var mid = width * 0.58, sc = (width * 0.34) / 0.3
        function X(x) { return mid + x * sc }

        // wall, floor, equilibrium and ±A
        ctx.fillStyle = c.faint; ctx.fillRect(0, floor - Style.space(70), wallX, Style.space(70))
        ctx.strokeStyle = c.grid; ctx.lineWidth = 1
        ctx.beginPath(); ctx.moveTo(0, floor + 0.5); ctx.lineTo(width, floor + 0.5); ctx.stroke()
        ctx.textAlign = "center"
        var marks = [[0, "x = 0", c.grid], [s.A, "+A", c.faint], [-s.A, "\u2212A", c.faint]]
        marks.forEach(function(m) {
          ctx.strokeStyle = m[2]; ctx.setLineDash([4, 4])
          ctx.beginPath(); ctx.moveTo(X(m[0]), floor - Style.space(80)); ctx.lineTo(X(m[0]), floor); ctx.stroke()
          ctx.setLineDash([]); ctx.fillStyle = c.dim
          ctx.fillText(m[1], X(m[0]), floor + lab.fontPx + 6)
        })

        // the spring: a zigzag from the wall to the block
        var left = X(n.x) - bw / 2, cy = floor - bh / 2
        var coils = 12, amp = Style.space(8), lead = Style.space(8)
        ctx.strokeStyle = c.fg; ctx.lineWidth = 1.5
        ctx.beginPath(); ctx.moveTo(wallX, cy); ctx.lineTo(wallX + lead, cy)
        var span = left - lead - wallX - lead
        for (var i = 1; i <= coils * 2; i++) ctx.lineTo(wallX + lead + span * i / (coils * 2), cy + (i === coils * 2 ? 0 : (i % 2 ? -amp : amp)))
        ctx.lineTo(left, cy); ctx.stroke()

        // the block
        ctx.fillStyle = c.fg
        ctx.fillRect(left, floor - bh, bw, bh)

        // v and a arrows above it, each to its own scale
        var top = floor - bh - Style.space(10), cx = X(n.x)
        var vmax = s.A * s.omega, amax = s.A * s.omega * s.omega
        ctx.textAlign = "left"
        if (Math.abs(n.v) > vmax * 0.02) {
          Plot.arrow(ctx, cx, top, cx + n.v / vmax * Style.space(50), top, lab.cv, 2.5)
          ctx.fillStyle = lab.cv; ctx.fillText("v", cx + n.v / vmax * Style.space(50) + (n.v > 0 ? 4 : -12), top + lab.fontPx / 2 - 1)
        }
        var ay = top - Style.space(16)
        if (Math.abs(n.a) > amax * 0.02) {
          Plot.arrow(ctx, cx, ay, cx + n.a / amax * Style.space(50), ay, lab.ca, 2.5)
          ctx.fillStyle = lab.ca; ctx.fillText("a", cx + n.a / amax * Style.space(50) + (n.a > 0 ? 4 : -12), ay + lab.fontPx / 2 - 1)
        }
      }
    }

    Canvas {
      id: barChart
      width: parent.width - view2d.width - parent.spacing
      height: view2d.height
      onWidthChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var n = lab.now
        Plot.bars(ctx, { x: 0, y: 0, w: width, h: height }, [
          { label: lab.tr("sim.energy.k"), value: n.k, color: lab.cv },
          { label: lab.tr("sim.spring.us"), value: n.u, color: lab.cu },
          { label: lab.tr("sim.energy.total"), value: n.k + n.u, color: lab.fg }
        ], lab.s.energy, { c: lab.plotColors, font: lab.canvasFont, fontPx: lab.fontPx, valueText: lab.joules })
      }
    }
  }

  Canvas {
    id: graphs
    width: lab.sceneWidth
    height: 3 * Style.space(70) + 2 * Style.space(6) + lab.fontPx + Style.space(8)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var s = lab.s, h = Style.space(70), gap = Style.space(6)
      var base = { tmax: lab.duration, t: lab.t, font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors }
      var rows = [
        { label: "x (m)", lim: s.A, color: lab.fg, fn: function(tt) { return Sims.springAt(s, tt).x } },
        { label: "v (m/s)", lim: s.A * s.omega, color: lab.cv, fn: function(tt) { return Sims.springAt(s, tt).v } },
        { label: "a (m/s\u00B2)", lim: s.A * s.omega * s.omega, color: lab.ca, fn: function(tt) { return Sims.springAt(s, tt).a } }
      ]
      rows.forEach(function(r, i) {
        var o = { lo: -r.lim * 1.15, hi: r.lim * 1.15, label: r.label, series: [{ fn: r.fn, color: r.color }] }
        for (var k in base) o[k] = base[k]
        if (i === rows.length - 1) o.timeLabel = "t (s)"
        Plot.graph(ctx, { x: 0, y: i * (h + gap), w: width, h: h }, o)
      })
    }
  }
}
