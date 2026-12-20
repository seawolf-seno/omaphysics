import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Motion Lab: one cart, constant acceleration, from AceAP's kinematics
// simulation (src/modules/simulations/kinematics.ts). The track, an x–t
// graph and a v–t graph all read the same three numbers:
//
//   x(t) = x0 + v0·t + ½·a·t²      v(t) = v0 + a·t
//
// In a lesson the sliders change x0, v0 and a; under a question the values
// are the question's and only time moves. The timer runs only while playing.
Column {
  id: lab

  property var strings: null
  property var params: ({})
  property bool adjustable: true
  property string title: ""
  property string lead: ""
  property var explore: []

  property real x0: Number(params.x0 !== undefined ? params.x0 : 0)
  property real v0: Number(params.v0 !== undefined ? params.v0 : 4)
  property real a: Number(params.a !== undefined ? params.a : -1)
  readonly property real duration: Math.max(1, Number(params.duration !== undefined ? params.duration : 8))
  property real t: 0
  property bool playing: false

  readonly property color fg: Commons.Color.popups.text
  readonly property color accent: Style.selectedStateColor(fg, Commons.Color.accent)

  function position(tt) { return x0 + v0 * tt + 0.5 * a * tt * tt }
  function velocity(tt) { return v0 + a * tt }
  function turnaround() { if (a === 0 || v0 === 0) return -1; var tt = -v0 / a; return tt > 0 ? tt : -1 }
  function distance(tt) {
    if (tt <= 0) return 0
    var turn = turnaround()
    if (turn < 0 || tt <= turn) return Math.abs(position(tt) - x0)
    return Math.abs(position(turn) - x0) + Math.abs(position(tt) - position(turn))
  }
  // Range of positions over the run, padded, for the track and the x–t axis.
  readonly property var xRange: {
    var lo = Math.min(position(0), position(duration)), hi = Math.max(position(0), position(duration))
    var turn = turnaround()
    if (turn > 0 && turn < duration) { lo = Math.min(lo, position(turn)); hi = Math.max(hi, position(turn)) }
    lo = Math.min(lo, 0); hi = Math.max(hi, 0)
    var pad = Math.max(1, (hi - lo) * 0.08)
    return [lo - pad, hi + pad]
  }
  readonly property var vRange: {
    var lo = Math.min(velocity(0), velocity(duration), 0), hi = Math.max(velocity(0), velocity(duration), 0)
    var pad = Math.max(0.5, (hi - lo) * 0.1)
    return [lo - pad, hi + pad]
  }

  function fmt(v) { return I18n.formatNumber(Math.round(v * 100) / 100, 2) }
  function reset() { playing = false; t = 0 }
  function repaint() { track.requestPaint(); graphs.requestPaint() }

  onTChanged: repaint()
  onX0Changed: { reset(); repaint() }
  onV0Changed: { reset(); repaint() }
  onAChanged: { reset(); repaint() }
  Component.onCompleted: repaint()

  spacing: Style.space(8)
  width: parent ? parent.width : 0

  Timer {
    interval: 33
    repeat: true
    running: lab.playing && lab.visible
    onTriggered: {
      var next = lab.t + interval / 1000
      if (next >= lab.duration) { lab.t = lab.duration; lab.playing = false } else lab.t = next
    }
  }

  Rectangle {
    width: parent.width
    height: inner.implicitHeight + Style.space(24)
    radius: Style.cornerRadius
    color: Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.04)
    border.width: Math.max(1, Style.space(1))
    border.color: Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.14)

    Column {
      id: inner
      x: Style.space(12)
      y: Style.space(12)
      width: parent.width - Style.space(24)
      spacing: Style.space(10)

      Row {
        spacing: Style.space(8)
        Plain { text: "\u{F1591}"; font.pixelSize: Style.font.icon; wrapMode: Text.NoWrap }
        Plain { text: lab.title !== "" ? lab.title : (lab.strings ? lab.strings.t("lab.title") : "Motion Lab"); font.bold: true; wrapMode: Text.NoWrap }
      }
      Plain { visible: lab.lead !== ""; width: parent.width; text: lab.lead; dim: true; font.pixelSize: Style.font.bodySmall }

      // ---- The track
      Canvas {
        id: track
        width: parent.width
        height: Style.space(56)
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var w = width, h = height
          var lo = lab.xRange[0], hi = lab.xRange[1]
          function px(x) { return Style.space(8) + (x - lo) / (hi - lo) * (w - Style.space(16)) }
          var y = h * 0.62
          ctx.strokeStyle = Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.35)
          ctx.lineWidth = 1
          ctx.beginPath(); ctx.moveTo(px(lo), y); ctx.lineTo(px(hi), y); ctx.stroke()
          // ticks every "nice" step
          var span = hi - lo
          var step = Math.pow(10, Math.floor(Math.log(span / 6) / Math.LN10))
          if (span / step > 12) step *= 2
          if (span / step > 12) step *= 2.5
          ctx.fillStyle = Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.55)
          ctx.font = Style.font.caption + "px \"" + Style.font.resolvedFamily + "\""
          ctx.textAlign = "center"
          for (var x = Math.ceil(lo / step) * step; x <= hi; x += step) {
            var X = px(x)
            ctx.beginPath(); ctx.moveTo(X, y - 3); ctx.lineTo(X, y + 3); ctx.stroke()
            ctx.fillText(String(Math.round(x * 100) / 100), X, y + Style.font.caption + 6)
          }
          // the cart
          var cx = px(lab.position(lab.t))
          ctx.fillStyle = lab.accent
          ctx.beginPath()
          ctx.roundedRect(cx - Style.space(12), y - Style.space(18), Style.space(24), Style.space(14), 3, 3)
          ctx.fill()
          // velocity arrow
          var v = lab.velocity(lab.t)
          if (Math.abs(v) > 0.01) {
            var len = Math.max(-1, Math.min(1, v / Math.max(Math.abs(lab.vRange[0]), Math.abs(lab.vRange[1])))) * Style.space(40)
            ctx.strokeStyle = lab.fg
            ctx.lineWidth = 2
            var ay = y - Style.space(24)
            ctx.beginPath(); ctx.moveTo(cx, ay); ctx.lineTo(cx + len, ay); ctx.stroke()
            var dir = len > 0 ? 1 : -1
            ctx.beginPath(); ctx.moveTo(cx + len, ay); ctx.lineTo(cx + len - dir * 5, ay - 4); ctx.lineTo(cx + len - dir * 5, ay + 4); ctx.closePath()
            ctx.fillStyle = lab.fg; ctx.fill()
          }
        }
      }

      // ---- x–t and v–t, drawn to now
      Canvas {
        id: graphs
        width: parent.width
        height: Style.space(110)
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var gap = Style.space(16)
          var gw = (width - gap) / 2, gh = height - Style.space(16)
          ctx.font = Style.font.caption + "px \"" + Style.font.resolvedFamily + "\""
          function plot(ox, label, range, fn) {
            ctx.strokeStyle = Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.3)
            ctx.lineWidth = 1
            ctx.strokeRect(ox + 0.5, 0.5, gw - 1, gh - 1)
            function py(v) { return gh - (v - range[0]) / (range[1] - range[0]) * gh }
            if (range[0] < 0 && range[1] > 0) {
              ctx.setLineDash([3, 3]); ctx.beginPath(); ctx.moveTo(ox, py(0)); ctx.lineTo(ox + gw, py(0)); ctx.stroke(); ctx.setLineDash([])
            }
            // the whole run, faint
            ctx.strokeStyle = Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.25)
            ctx.beginPath()
            for (var i = 0; i <= 60; i++) { var tt = lab.duration * i / 60; var X = ox + tt / lab.duration * gw; if (i) ctx.lineTo(X, py(fn(tt))); else ctx.moveTo(X, py(fn(tt))) }
            ctx.stroke()
            // up to now, bright
            ctx.strokeStyle = lab.accent
            ctx.lineWidth = 2
            ctx.beginPath()
            var steps = Math.max(1, Math.round(60 * lab.t / lab.duration))
            for (var k = 0; k <= steps; k++) { var t2 = lab.t * k / steps; var X2 = ox + t2 / lab.duration * gw; if (k) ctx.lineTo(X2, py(fn(t2))); else ctx.moveTo(X2, py(fn(t2))) }
            ctx.stroke()
            ctx.fillStyle = Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.6)
            ctx.fillText(label, ox + 6, Style.font.caption + 4)
            ctx.fillText("t (s)", ox + gw - Style.space(32), gh + Style.font.caption + 4)
          }
          plot(0, "x (m)", lab.xRange, lab.position)
          plot(gw + gap, "v (m/s)", lab.vRange, lab.velocity)
        }
      }

      Plain {
        width: parent.width
        font.pixelSize: Style.font.bodySmall
        text: lab.strings ? lab.strings.t("lab.readout").arg(lab.fmt(lab.t)).arg(lab.fmt(lab.position(lab.t))).arg(lab.fmt(lab.velocity(lab.t))).arg(lab.fmt(lab.distance(lab.t))) : ""
      }

      Row {
        spacing: Style.space(8)
        Button {
          text: lab.playing ? "\u{F03E4}  " + lab.strings.t("lab.pause") : "\u{F040A}  " + lab.strings.t("lab.play")
          bordered: true
          foreground: lab.fg
          onClicked: {
            if (lab.t >= lab.duration) lab.t = 0
            lab.playing = !lab.playing
          }
        }
        Button {
          text: "\u{F0709}  " + lab.strings.t("lab.reset")
          foreground: lab.fg
          onClicked: lab.reset()
        }
        PanelSlider {
          width: Style.space(200)
          anchors.verticalCenter: parent.verticalCenter
          minimum: 0
          maximum: lab.duration
          step: lab.duration / 100
          value: lab.t
          trackColor: Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.15)
          fillColor: lab.accent
          knobColor: lab.fg
          onMoved: function(v) { lab.playing = false; lab.t = v }
        }
      }

      // ---- Sliders for exploring (lessons only)
      Repeater {
        model: lab.adjustable ? [
          { key: "x0", label: "lab.x0", min: -10, max: 10, unit: "m" },
          { key: "v0", label: "lab.v0", min: -10, max: 10, unit: "m/s" },
          { key: "a", label: "lab.a", min: -5, max: 5, unit: "m/s²" }
        ] : []
        Row {
          required property var modelData
          spacing: Style.space(10)
          Plain { width: Style.space(160); anchors.verticalCenter: parent.verticalCenter; text: lab.strings.t(parent.modelData.label); font.pixelSize: Style.font.bodySmall; wrapMode: Text.NoWrap }
          PanelSlider {
            width: Style.space(220)
            anchors.verticalCenter: parent.verticalCenter
            minimum: parent.modelData.min
            maximum: parent.modelData.max
            step: 0.5
            value: lab[parent.modelData.key]
            trackColor: Qt.rgba(lab.fg.r, lab.fg.g, lab.fg.b, 0.15)
            fillColor: lab.accent
            knobColor: lab.fg
            onMoved: function(v) { lab[parent.modelData.key] = Math.round(v * 2) / 2 }
          }
          Plain { anchors.verticalCenter: parent.verticalCenter; text: lab.fmt(lab[parent.modelData.key]) + " " + parent.modelData.unit; font.pixelSize: Style.font.bodySmall; wrapMode: Text.NoWrap }
        }
      }

      Column {
        visible: lab.explore.length > 0
        width: parent.width
        spacing: Style.space(4)
        Plain { text: lab.strings ? lab.strings.t("lab.try") : ""; font.bold: true; font.pixelSize: Style.font.bodySmall }
        Repeater {
          model: lab.explore
          Rich { required property var modelData; width: inner.width; html: "• " + modelData; font.pixelSize: Style.font.bodySmall }
        }
      }
    }
  }
}
