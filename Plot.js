.pragma library

// Drawing helpers shared by the simulations' Canvas items. Colors come in
// ready-made from QML (`c`: { fg, dim, faint, grid }), so this file needs
// nothing from the theme. All text drawn here is fixed labels and numbers.

function fmt(v) {
  var r = Math.round(v * 100) / 100
  return (Math.abs(r) < 1e-9 ? 0 : r).toString()
}

// The next "round" number at or above v: 1, 1.5, 2, 2.5, 3, 4, 5, 6, 8 × 10ⁿ.
function niceCeil(v) {
  if (v <= 0) return 0
  var p = Math.pow(10, Math.floor(Math.log(v) / Math.LN10))
  var steps = [1, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10]
  for (var i = 0; i < steps.length; i++) if (steps[i] * p >= v - 1e-9) return steps[i] * p
  return 10 * p
}

function arrow(ctx, x1, y1, x2, y2, color, width) {
  var len = Math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1))
  if (len < 2) return
  var ux = (x2 - x1) / len, uy = (y2 - y1) / len
  var head = Math.min(7, len * 0.6)
  ctx.strokeStyle = color
  ctx.fillStyle = color
  ctx.lineWidth = width || 2
  ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2 - ux * head * 0.6, y2 - uy * head * 0.6); ctx.stroke()
  ctx.beginPath()
  ctx.moveTo(x2, y2)
  ctx.lineTo(x2 - ux * head - uy * head * 0.55, y2 - uy * head + ux * head * 0.55)
  ctx.lineTo(x2 - ux * head + uy * head * 0.55, y2 - uy * head - ux * head * 0.55)
  ctx.closePath(); ctx.fill()
}

// A graph of one or more quantities against time, in box b ({x, y, w, h}).
// o: { lo, hi, tmax, t, label, font, fontPx, c, series: [{ fn, color, dash }] }
// The label and the scale ("lo … hi") sit in a row above the plot, so no
// curve runs through them.
// Each series is drawn faint for the whole run and bright up to now, with a
// dot at now; a cursor line marks now across the plot.
function graph(ctx, b, o) {
  var c = o.c
  var band = o.fontPx + 5
  var outer = b
  b = { x: outer.x, y: outer.y + band, w: outer.w, h: outer.h - band }
  var lo = o.lo < 0 ? -niceCeil(-o.lo) : o.lo, hi = o.hi > 0 ? niceCeil(o.hi) : o.hi
  if (hi - lo < 1e-9) { hi = lo + 1 }
  function px(t) { return b.x + t / o.tmax * b.w }
  function py(v) { return b.y + b.h - (v - lo) / (hi - lo) * b.h }
  ctx.font = o.font
  ctx.lineWidth = 1
  ctx.strokeStyle = c.grid
  ctx.strokeRect(b.x + 0.5, b.y + 0.5, b.w - 1, b.h - 1)
  if (lo < 0 && hi > 0) {
    ctx.setLineDash([3, 3]); ctx.beginPath(); ctx.moveTo(b.x, py(0)); ctx.lineTo(b.x + b.w, py(0)); ctx.stroke(); ctx.setLineDash([])
  }
  var n = 120
  o.series.forEach(function(s) {
    ctx.strokeStyle = c.faint
    ctx.lineWidth = 1
    ctx.setLineDash(s.dash ? [4, 3] : [])
    ctx.beginPath()
    for (var i = 0; i <= n; i++) { var tt = o.tmax * i / n; if (i) ctx.lineTo(px(tt), py(s.fn(tt))); else ctx.moveTo(px(tt), py(s.fn(tt))) }
    ctx.stroke()
    ctx.strokeStyle = s.color
    ctx.lineWidth = 2
    ctx.beginPath()
    var steps = Math.max(1, Math.round(n * o.t / o.tmax))
    for (var k = 0; k <= steps; k++) { var t2 = o.t * k / steps; if (k) ctx.lineTo(px(t2), py(s.fn(t2))); else ctx.moveTo(px(t2), py(s.fn(t2))) }
    ctx.stroke()
    ctx.setLineDash([])
    ctx.fillStyle = s.color
    ctx.beginPath(); ctx.arc(px(o.t), py(s.fn(o.t)), 3, 0, 2 * Math.PI); ctx.fill()
  })
  if (o.t > 0) {
    ctx.strokeStyle = c.grid
    ctx.lineWidth = 1
    ctx.beginPath(); ctx.moveTo(px(o.t), b.y); ctx.lineTo(px(o.t), b.y + b.h); ctx.stroke()
  }
  ctx.fillStyle = c.dim
  ctx.textAlign = "left"
  ctx.fillText(o.label, b.x + 2, outer.y + o.fontPx)
  ctx.textAlign = "right"
  ctx.fillText(fmt(lo) + " \u2026 " + fmt(hi), b.x + b.w - 2, outer.y + o.fontPx)
  if (o.timeLabel) ctx.fillText(o.timeLabel, b.x + b.w - 2, b.y + b.h + o.fontPx + 4)
  ctx.textAlign = "left"
}

// Energy bars in box b. items: [{ label, value, color }], scaled so `max`
// fills the box (less the label rows). Values are written above each bar.
function bars(ctx, b, items, max, o) {
  var c = o.c
  var n = items.length
  var gap = Math.max(6, b.w * 0.06)
  var bw = (b.w - gap * (n + 1)) / n
  var top = b.y + o.fontPx + 6
  var base = b.y + b.h - o.fontPx - 6
  var h = base - top
  ctx.font = o.font
  ctx.strokeStyle = c.grid
  ctx.lineWidth = 1
  ctx.beginPath(); ctx.moveTo(b.x, base + 0.5); ctx.lineTo(b.x + b.w, base + 0.5); ctx.stroke()
  ctx.textAlign = "center"
  items.forEach(function(it, i) {
    var x = b.x + gap + i * (bw + gap)
    var v = Math.max(0, it.value)
    var bh = max > 0 ? Math.min(1, v / max) * h : 0
    ctx.fillStyle = it.color
    ctx.fillRect(x, base - bh, bw, bh)
    if (it.outline) { ctx.strokeStyle = it.color; ctx.strokeRect(x + 0.5, top + 0.5, bw - 1, h) }
    ctx.fillStyle = c.fg
    ctx.fillText(o.valueText ? o.valueText(v) : fmt(v), x + bw / 2, base - bh - 4)
    ctx.fillStyle = c.dim
    ctx.fillText(it.label, x + bw / 2, base + o.fontPx + 4)
  })
  ctx.textAlign = "left"
}

// Bars that can go below zero (momentum, force), from a zero line across
// the middle of box b. items: [{ label, value, color }]; `max` is the size
// that fills half the box.
function signedBars(ctx, b, items, max, o) {
  var c = o.c
  var n = items.length
  var gap = Math.max(6, b.w * 0.06)
  var bw = (b.w - gap * (n + 1)) / n
  var top = b.y + o.fontPx + 6
  var bottom = b.y + b.h - 2 * o.fontPx - 10
  var zero = (top + bottom) / 2, half = (bottom - top) / 2
  ctx.font = o.font
  ctx.strokeStyle = c.grid
  ctx.lineWidth = 1
  ctx.beginPath(); ctx.moveTo(b.x, zero + 0.5); ctx.lineTo(b.x + b.w, zero + 0.5); ctx.stroke()
  ctx.textAlign = "center"
  items.forEach(function(it, i) {
    var x = b.x + gap + i * (bw + gap)
    var h = max > 0 ? Math.max(-1, Math.min(1, it.value / max)) * half : 0
    ctx.fillStyle = it.color
    if (h >= 0) ctx.fillRect(x, zero - h, bw, h); else ctx.fillRect(x, zero, bw, -h)
    ctx.fillStyle = c.fg
    var txt = o.valueText ? o.valueText(it.value) : fmt(it.value)
    if (h >= 0) ctx.fillText(txt, x + bw / 2, zero - h - 4); else ctx.fillText(txt, x + bw / 2, zero - h + o.fontPx + 2)
    ctx.fillStyle = c.dim
    ctx.fillText(it.label, x + bw / 2, b.y + b.h - 4)
  })
  ctx.textAlign = "left"
}

// The shape library for prediction choices: each maps 0 ≤ u ≤ 1 to a value
// in −1…1, drawn by MiniGraph.qml.
function shape(name, u) {
  switch (name) {
  case "flat-pos": return 0.6
  case "flat-zero": return 0
  case "line-down": return 0.8 - 1.6 * u
  case "line-down-pos": return 0.8 - 0.5 * u
  case "line-up": return -0.2 + 0.9 * u
  case "hump": return -0.8 + 1.6 * Math.sin(Math.PI * u)
  case "valley": return 0.8 - 1.6 * Math.sin(Math.PI * u)
  case "decay": return -0.8 + 1.6 * Math.exp(-2.2 * u)
  case "ramp-flat": return u < 0.4 ? -0.7 + 3.25 * u : 0.6
  case "drop-flat": return u < 0.35 ? 0.6 : (u < 0.5 ? 0.6 - (u - 0.35) / 0.15 * 0.7 : -0.1)
  case "cos": return 0.8 * Math.cos(2 * Math.PI * u)
  case "sin": return 0.8 * Math.sin(2 * Math.PI * u)
  case "neg-sin": return -0.8 * Math.sin(2 * Math.PI * u)
  case "neg-cos": return -0.8 * Math.cos(2 * Math.PI * u)
  }
  return 0
}

var SHAPES = ["flat-pos", "flat-zero", "line-down", "line-down-pos", "line-up", "hump", "valley", "decay", "ramp-flat", "drop-flat", "cos", "sin", "neg-sin", "neg-cos"]
