import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Sims.js" as Sims
import "Plot.js" as Plot

// Ramp race: a block (frictionless, β = 0), a solid sphere, a solid
// cylinder, a hollow sphere and a hoop released together (Sims.racer).
// Each lane shows how far it has rolled; beside each, its kinetic energy
// per kilogram split into moving and spinning. Everyone has the same total
// at the same height; the more of it that goes into spin, the slower.
SimFrame {
  id: lab

  property real rise: num(params.h, 1)
  property real angle: num(params.angle, 20)

  readonly property var racers: Sims.RACERS.map(function(r) { return { key: r.key, beta: r.beta, run: Sims.racer(r.beta, rise, angle) } })
  readonly property var slowest: racers[racers.length - 1].run

  icon: "\u{F0DFF}"
  duration: num(params.duration, Math.ceil(slowest.tEnd * 10) / 10 + 0.3)
  sliders: [
    { key: "rise", label: "sim.ramp.height", min: 0.5, max: 2, step: 0.25, unit: "m", decimals: 2 },
    { key: "angle", label: "sim.ramp.angle", min: 10, max: 40, step: 5, unit: "\u00B0", decimals: 0 }
  ]
  readout: tr("sim.ramp.readout").arg(fmt(t, 2)).arg(fmt(racers[0].run.tEnd, 2)).arg(fmt(slowest.tEnd, 2))

  function repaint() { view2d.requestPaint() }
  onTChanged: repaint()
  onRacersChanged: { reset(); repaint() }
  onFgChanged: repaint()
  Component.onCompleted: repaint()

  Canvas {
    id: view2d
    width: lab.sceneWidth
    height: Style.space(40) * lab.racers.length + lab.fontPx + Style.space(16)
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var c = lab.plotColors
      ctx.font = lab.canvasFont
      var nameW = Style.space(130), barW = Style.space(180), gap = Style.space(14)
      var laneX = nameW, laneW = width - nameW - barW - 2 * gap
      var barX = width - barW
      var row = Style.space(40)
      var emax = Sims.G * lab.rise
      ctx.fillStyle = c.dim
      ctx.fillText(lab.tr("sim.ramp.finish"), laneX + laneW - ctx.measureText(lab.tr("sim.ramp.finish")).width, lab.fontPx)
      ctx.fillText(lab.tr("sim.ramp.split"), barX, lab.fontPx)
      lab.racers.forEach(function(r, i) {
        var y = lab.fontPx + Style.space(10) + i * row
        var s = Sims.racerAt(r.run, lab.t)
        var mid = y + row / 2 - 4
        // lane
        ctx.strokeStyle = c.grid; ctx.lineWidth = 1
        ctx.beginPath(); ctx.moveTo(laneX, mid + 11.5); ctx.lineTo(laneX + laneW, mid + 11.5); ctx.stroke()
        ctx.beginPath(); ctx.moveTo(laneX + laneW + 0.5, y + 4); ctx.lineTo(laneX + laneW + 0.5, mid + 12); ctx.stroke()
        // the racer, with a spoke so the spin shows
        var rad = 10, X = laneX + rad + s.d / r.run.L * (laneW - 2 * rad)
        ctx.fillStyle = s.done ? lab.amber : lab.blue
        if (r.beta === 0) ctx.fillRect(X - rad, mid + 11 - 2 * rad, 2 * rad, 2 * rad)
        else {
          ctx.beginPath(); ctx.arc(X, mid + 1, rad, 0, 2 * Math.PI)
          if (r.key === "hoop" || r.key === "shell") { ctx.lineWidth = r.key === "hoop" ? 3 : 4; ctx.strokeStyle = ctx.fillStyle; ctx.stroke() } else ctx.fill()
          var turn = s.d / 0.1   // a 10 cm radius, for drawing only
          ctx.strokeStyle = lab.bg; ctx.lineWidth = 2
          if (r.key === "hoop" || r.key === "shell") ctx.strokeStyle = c.fg
          ctx.beginPath(); ctx.moveTo(X, mid + 1); ctx.lineTo(X + Math.cos(turn) * rad, mid + 1 + Math.sin(turn) * rad); ctx.stroke()
        }
        // name and β
        ctx.fillStyle = c.fg
        ctx.fillText(lab.tr("sim.ramp." + r.key), 0, mid - 2)
        ctx.fillStyle = c.dim
        ctx.fillText(s.done ? lab.tr("sim.ramp.time").arg(lab.fmt(r.run.tEnd, 2)) : (r.beta === 0 ? lab.tr("sim.ramp.noSpin") : "I = " + lab.fmt(r.beta, 2) + " MR\u00B2"), 0, mid + lab.fontPx + 1)
        // energy per kilogram, stacked: moving then spinning
        var full = barW - Style.space(64)
        ctx.fillStyle = c.faint; ctx.fillRect(barX, mid - 6, full, 14)
        var wT = s.kTrans / emax * full, wR = s.kRot / emax * full
        ctx.fillStyle = lab.blue; ctx.fillRect(barX, mid - 6, wT, 14)
        ctx.fillStyle = lab.red; ctx.fillRect(barX + wT, mid - 6, wR, 14)
        ctx.fillStyle = c.dim
        ctx.fillText(lab.fmt(s.v, 1) + " m/s", barX + full + 4, mid + 5)
      })
      // legend
      var ly = height - 4
      ctx.fillStyle = lab.blue; ctx.fillRect(barX, ly - 9, 10, 10)
      ctx.fillStyle = c.dim; ctx.fillText(lab.tr("sim.ramp.moving"), barX + 14, ly)
      var off = barX + 14 + ctx.measureText(lab.tr("sim.ramp.moving")).width + 12
      ctx.fillStyle = lab.red; ctx.fillRect(off, ly - 9, 10, 10)
      ctx.fillStyle = c.dim; ctx.fillText(lab.tr("sim.ramp.spinning"), off + 14, ly)
    }
  }
}
