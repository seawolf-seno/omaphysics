.pragma library

// The physics behind Omaphysics' simulations, kept apart from the drawing so
// Node can test it (test/sims.test.mjs). Our own code, not AceAP's: every
// model here is the standard AP Physics 1 one, with its simplifications
// written next to it. SI units throughout; g = 9.8 m/s² as in the lessons.

var G = 9.8

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// ───────────────────────── Projectile ─────────────────────────
// No air resistance. Launched from height h0 (m) at speed v0 (m/s) and angle
// angleDeg above the horizontal; lands on the ground at y = 0.

function projectile(v0, angleDeg, h0) {
  var th = angleDeg * Math.PI / 180
  var vx = v0 * Math.cos(th)
  var vy0 = v0 * Math.sin(th)
  if (Math.abs(vx) < 1e-9) vx = 0
  if (Math.abs(vy0) < 1e-9) vy0 = 0
  var tFlight = (vy0 + Math.sqrt(vy0 * vy0 + 2 * G * Math.max(0, h0))) / G
  var tTop = vy0 > 0 ? vy0 / G : 0
  return {
    vx: vx, vy0: vy0, h0: h0,
    tFlight: tFlight,
    tTop: tTop,
    range: vx * tFlight,
    maxHeight: h0 + vy0 * tTop - 0.5 * G * tTop * tTop
  }
}

function projectileAt(p, t) {
  return { x: p.vx * t, y: p.h0 + p.vy0 * t - 0.5 * G * t * t, vx: p.vx, vy: p.vy0 - G * t }
}

// ───────────────────────── Cart on a track ─────────────────────────
// A cart in a bowl-shaped track, y(x) = H·((x − L/2)/(L/2))², released from
// rest at height h on the left. U = mgy with the bottom of the bowl as zero.
// Friction is the incline model μmg·cosθ along the track; it leaves out the
// extra normal force a curved track adds, which AP problems also ignore.
// Integrated along the track in small steps and sampled 60 times a second,
// so scrubbing the time slider is a lookup.

var TRACK_H = 5
var TRACK_L = 10

function trackY(x) { var u = (x - TRACK_L / 2) / (TRACK_L / 2); return TRACK_H * u * u }
function trackSlope(x) { return 2 * TRACK_H * (x - TRACK_L / 2) / ((TRACK_L / 2) * (TRACK_L / 2)) }
function releaseX(h) { return TRACK_L / 2 - (TRACK_L / 2) * Math.sqrt(clamp(h, 0, TRACK_H) / TRACK_H) }

function cartRun(h, m, mu, duration) {
  var dt = 1 / 2000
  var perSample = 2000 / 60
  var x = releaseX(h), w = 0, eth = 0
  var samples = []
  var steps = Math.round(duration * 2000)
  function sample(t) {
    var y = trackY(x)
    var k = 0.5 * m * w * w, u = m * G * y
    samples.push({ t: t, x: x, y: y, speed: Math.abs(w), k: k, u: u, eth: eth, mech: k + u, total: k + u + eth })
  }
  function accel(xx, ww) {
    var s = trackSlope(xx)
    var n = Math.sqrt(1 + s * s)
    var along = -G * s / n                 // gravity along the track, +x direction
    var fric = mu * G / n                  // μg·cosθ
    if (Math.abs(ww) > 1e-6) return along - (ww > 0 ? fric : -fric)
    return Math.abs(along) <= fric ? 0 : along - (along > 0 ? fric : -fric)
  }
  sample(0)
  for (var i = 1; i <= steps; i++) {
    // Midpoint step in (x, w), where w is speed along the track.
    var s0 = trackSlope(x), n0 = Math.sqrt(1 + s0 * s0)
    var a0 = accel(x, w)
    var xm = x + 0.5 * dt * w / n0, wm = w + 0.5 * dt * a0
    var sm = trackSlope(xm), nm = Math.sqrt(1 + sm * sm)
    var am = accel(xm, wm)
    var wNew = w + dt * am
    // Friction cannot reverse the motion: stop where it would.
    if (mu > 0 && w !== 0 && wNew * w < 0) {
      var slopeHere = trackSlope(x)
      var nh = Math.sqrt(1 + slopeHere * slopeHere)
      if (Math.abs(G * slopeHere / nh) <= mu * G / nh) wNew = 0
    }
    var ds = dt * wm
    x += ds / nm
    eth += mu * m * G / nm * Math.abs(ds)
    w = wNew
    if (i % perSample < 1) sample(i * dt)
  }
  if (samples.length < Math.round(duration * 60) + 1) sample(duration)
  return samples
}

function cartAt(samples, t) {
  if (!samples || !samples.length) return null
  var i = clamp(Math.round(t * 60), 0, samples.length - 1)
  return samples[i]
}

// ───────────────────────── Mass on a spring ─────────────────────────
// Ideal spring, no friction, horizontal. Pulled to x = +A and released at
// t = 0, so x = A·cos ωt with ω = √(k/m).

function spring(A, m, k) {
  var w = Math.sqrt(k / m)
  return { A: A, m: m, k: k, omega: w, period: 2 * Math.PI / w, energy: 0.5 * k * A * A }
}

function springAt(s, t) {
  var x = s.A * Math.cos(s.omega * t)
  var v = -s.A * s.omega * Math.sin(s.omega * t)
  var a = -s.omega * s.omega * x
  return { x: x, v: v, a: a, k: 0.5 * s.m * v * v, u: 0.5 * s.k * x * x }
}
