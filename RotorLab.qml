import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Rotor lab: two rotors side by side, each a rod with two 0.5 kg masses at
// radius r, spun up by a weight hanging from a string wound on a 2 cm axle
// (Sims.rotor). Moving the masses outward raises I as r², so the same
// torque spins the rotor up far more slowly; a heavier weight gives more
// torque. Below, ω against time for both: the slope is α = τ/I.
SimFrame {
  id: lab

  property real rA: num(params.rA, 0.1)
  property real rB: num(params.rB, 0.2)
  property real mA: num(params.mA, 0.2)
  property real mB: num(params.mB, 0.2)

  readonly property var a: Sims.rotor(rA, mA)
  readonly property var b: Sims.rotor(rB, mB)
  readonly property var nowA: Sims.rotorAt(a, t)
  readonly property var nowB: Sims.rotorAt(b, t)

  icon: "\u{F0D57}"
  duration: num(params.duration, 6)
  sliders: [
    { key: "rA", label: "sim.rotor.rA", min: 0.05, max: 0.3, step: 0.05, unit: "m", decimals: 2 },
    { key: "rB", label: "sim.rotor.rB", min: 0.05, max: 0.3, step: 0.05, unit: "m", decimals: 2 },
    { key: "mA", label: "sim.rotor.mA", min: 0.05, max: 0.5, step: 0.05, unit: "kg", decimals: 2 },
    { key: "mB", label: "sim.rotor.mB", min: 0.05, max: 0.5, step: 0.05, unit: "kg", decimals: 2 }
  ]
  readout: tr("sim.rotor.readout").arg(fmt(t, 1)).arg(fmt(a.I, 4)).arg(fmt(b.I, 4)).arg(fmt(a.alpha, 1)).arg(fmt(b.alpha, 1)).arg(fmt(nowA.omega, 1)).arg(fmt(nowB.omega, 1))

  function repaint() { view2d.requestPaint(); graph.requestPaint() }
  onTChanged: repaint()
  onAChanged: { reset(); repaint() }
  onBChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Canvas {
    id: view2d
    width: lab.sceneWidth
    height: Style.space(230)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var c = lab.plotColors
      ctx.font = lab.canvasFont
      var ppm = Style.space(190)              // pixels per metre for the rotor
      var dropScale = Style.space(110)        // pixels per metre of fall
      function draw(cx, ro, st, color, name) {
        var hubY = Style.space(80)
        // rod and masses, turned through θ
        var cs = Math.cos(st.theta), sn = Math.sin(st.theta)
        var reach = Math.max(ro.r, 0.05) * ppm
        ctx.strokeStyle = c.dim; ctx.lineWidth = 3
        ctx.beginPath(); ctx.moveTo(cx - cs * Style.space(62), hubY - sn * Style.space(62)); ctx.lineTo(cx + cs * Style.space(62), hubY + sn * Style.space(62)); ctx.stroke()
        ctx.fillStyle = color
        ;[-1, 1].forEach(function(s) { ctx.beginPath(); ctx.arc(cx + s * cs * reach, hubY + s * sn * reach, Style.space(8), 0, 2 * Math.PI); ctx.fill() })
        // hub and axle
        ctx.fillStyle = c.fg; ctx.beginPath(); ctx.arc(cx, hubY, Style.space(5), 0, 2 * Math.PI); ctx.fill()
        // string from the axle's edge down to the weight
        var ax = cx + Style.space(5)
        var wy = hubY + Style.space(26) + st.drop * dropScale
        ctx.strokeStyle = c.dim; ctx.lineWidth = 1
        if (st.attached) { ctx.beginPath(); ctx.moveTo(ax, hubY); ctx.lineTo(ax, wy); ctx.stroke() }
        var ws = Style.space(10) + ro.m * Style.space(24)
        ctx.fillStyle = st.attached ? c.fg : c.faint
        ctx.fillRect(ax - ws / 2, wy, ws, ws * 0.8)
        // labels
        ctx.fillStyle = c.dim; ctx.textAlign = "center"
        ctx.fillText(name, cx, lab.fontPx + 2)
        ctx.fillText(lab.tr("sim.rotor.label").arg(lab.fmt(ro.r, 2)).arg(lab.fmt(ro.m, 2)), cx, lab.fontPx * 2 + 6)
        if (!st.attached) ctx.fillText(lab.tr("sim.rotor.coasting"), cx, height - 4)
      }
      draw(width * 0.27, lab.a, lab.nowA, lab.blue, lab.tr("sim.rotor.a"))
      draw(width * 0.73, lab.b, lab.nowB, lab.amber, lab.tr("sim.rotor.b"))
      ctx.textAlign = "left"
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
      var top = Math.max(Sims.rotorAt(lab.a, lab.duration).omega, Sims.rotorAt(lab.b, lab.duration).omega, 1)
      Plot.graph(ctx, { x: 0, y: 0, w: width, h: height - lab.fontPx - Style.space(8) }, {
        lo: 0, hi: top * 1.05, tmax: lab.duration, t: lab.t, label: "\u03C9 (rad/s)", timeLabel: "t (s)",
        font: lab.canvasFont, fontPx: lab.fontPx, c: lab.plotColors,
        series: [
          { fn: function(tt) { return Sims.rotorAt(lab.a, tt).omega }, color: lab.blue },
          { fn: function(tt) { return Sims.rotorAt(lab.b, tt).omega }, color: lab.amber }
        ]
      })
    }
  }
}
