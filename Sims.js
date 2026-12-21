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

// ───────────────────────── Pushing a box ─────────────────────────
// A box of mass m on a level floor, pushed to the right with a constant
// force F, starting at speed v0 ≥ 0. Kinetic friction μk·mg while sliding;
// static friction up to μs·mg, with μs = μk + 0.1 (a typical gap; stated in
// the lab). Piecewise exact: slide with a = (F − μk·mg)/m until it stops,
// then stay put unless F beats the static limit.

function box(F, m, muK, v0) {
  var muS = muK + 0.1
  var fk = muK * m * G, fsMax = muS * m * G
  var aSlide = (F - fk) / m
  var b = { F: F, m: m, muK: muK, muS: muS, fk: fk, fsMax: fsMax, v0: v0, aSlide: aSlide, tStop: -1, startsAtRest: v0 <= 0 }
  if (v0 > 0 && aSlide < 0) b.tStop = v0 / -aSlide
  return b
}

function boxAt(b, t) {
  if (b.startsAtRest) {
    if (b.F > b.fsMax) return { x: 0.5 * b.aSlide * t * t, v: b.aSlide * t, a: b.aSlide, friction: -b.fk, sliding: true }
    return { x: 0, v: 0, a: 0, friction: -b.F, sliding: false }
  }
  if (b.tStop < 0 || t <= b.tStop) return { x: b.v0 * t + 0.5 * b.aSlide * t * t, v: b.v0 + b.aSlide * t, a: b.aSlide, friction: -b.fk, sliding: true }
  var xs = b.v0 * b.tStop + 0.5 * b.aSlide * b.tStop * b.tStop
  // Stopped: F < fk < fsMax, so static friction holds it.
  return { x: xs, v: 0, a: 0, friction: -b.F, sliding: false }
}

// ───────────────────────── Two carts collide ─────────────────────────
// Carts on a level track with spring bumpers (k), plus a damper chosen so a
// free bounce has restitution e. Forces on the two carts are equal and
// opposite at every step, so total momentum is conserved to rounding. The
// bumper only pushes (force ≥ 0), which makes a part-bouncy collision come
// out a little bouncier than e (about 0.55 for e = 0.5); the lab shows the
// kinetic energy it actually keeps, never e itself. With e = 0 the carts lock together once
// their relative velocity reaches zero: perfectly inelastic.

var CART_W = 0.4

function collisionRun(m1, m2, v1, v2, e, duration) {
  var k = 300
  var mu = m1 * m2 / (m1 + m2)
  var le = Math.log(Math.max(e, 1e-6))
  var zeta = e >= 1 ? 0 : (e <= 0 ? 1 : -le / Math.sqrt(Math.PI * Math.PI + le * le))
  var c = 2 * zeta * Math.sqrt(k * mu)
  var x1 = -0.8, x2 = 0.2
  var dt = 1 / 4000, perSample = 4000 / 60
  var stuck = false
  var samples = []
  var steps = Math.round(duration * 4000)
  function force(xa, xb, va, vb) {
    if (stuck) return 0
    var overlap = CART_W - (xb - xa)
    if (overlap <= 0) return 0
    return Math.max(0, k * overlap + c * (va - vb))   // pushes cart 2 forward, cart 1 back
  }
  var f = force(x1, x2, v1, v2)
  function sample(t) {
    samples.push({ t: t, x1: x1, x2: x2, v1: v1, v2: v2, p1: m1 * v1, p2: m2 * v2, k1: 0.5 * m1 * v1 * v1, k2: 0.5 * m2 * v2 * v2, f: f, stuck: stuck })
  }
  sample(0)
  var touched = false
  for (var i = 1; i <= steps; i++) {
    // Velocity Verlet with the same contact force, opposite signs, on each cart.
    var h1 = v1 - f / m1 * dt / 2, h2 = v2 + f / m2 * dt / 2
    x1 += h1 * dt; x2 += h2 * dt
    var fNew = force(x1, x2, h1, h2)
    v1 = h1 - fNew / m1 * dt / 2; v2 = h2 + fNew / m2 * dt / 2
    f = fNew
    if (f > 0) touched = true
    if (e <= 0 && touched && !stuck && v1 - v2 <= 0) {
      var vc = (m1 * v1 + m2 * v2) / (m1 + m2)
      v1 = vc; v2 = vc; stuck = true; f = 0
    }
    if (i % perSample < 1) sample(i * dt)
  }
  if (samples.length < Math.round(duration * 60) + 1) sample(duration)
  return samples
}

function sampleAt(samples, t) {
  if (!samples || !samples.length) return null
  return samples[clamp(Math.round(t * 60), 0, samples.length - 1)]
}

// ───────────────────────── Two rotors ─────────────────────────
// A rotor: a light hub (I0) and a rod carrying two masses mr at radius r. A
// string wound on an axle of radius R hangs a weight m. Falling weight and
// rotor share α = mgR / (I + mR²) until the string runs out after `drop`
// metres; then the rotor coasts at constant ω (frictionless axle).

var ROTOR_I0 = 0.001
var ROTOR_AXLE = 0.02
var ROTOR_MASS = 0.5
var ROTOR_DROP = 1.0

function rotor(r, m) {
  var I = ROTOR_I0 + 2 * ROTOR_MASS * r * r
  var alpha = m * G * ROTOR_AXLE / (I + m * ROTOR_AXLE * ROTOR_AXLE)
  var a = alpha * ROTOR_AXLE
  return { r: r, m: m, I: I, alpha: alpha, a: a, torque: I * alpha, tOut: Math.sqrt(2 * ROTOR_DROP / a) }
}

function rotorAt(ro, t) {
  if (t <= ro.tOut) return { omega: ro.alpha * t, theta: 0.5 * ro.alpha * t * t, drop: 0.5 * ro.a * t * t, attached: true }
  var w = ro.alpha * ro.tOut
  return { omega: w, theta: 0.5 * ro.alpha * ro.tOut * ro.tOut + w * (t - ro.tOut), drop: ROTOR_DROP, attached: false }
}

// ───────────────────────── Ramp race ─────────────────────────
// Objects released from rest at height h on a ramp at angle θ, rolling
// without slipping, I = βMR². Energy gives a = g·sinθ / (1 + β); M and R
// cancel. β = 0 is a block sliding on a frictionless ramp.

var RACERS = [
  { key: "block", beta: 0 },
  { key: "sphere", beta: 0.4 },
  { key: "cylinder", beta: 0.5 },
  { key: "shell", beta: 2 / 3 },
  { key: "hoop", beta: 1 }
]

function racer(beta, h, angleDeg) {
  var s = Math.sin(angleDeg * Math.PI / 180)
  var a = G * s / (1 + beta)
  var L = h / s
  return { beta: beta, a: a, L: L, tEnd: Math.sqrt(2 * L / a), vEnd: Math.sqrt(2 * G * h / (1 + beta)) }
}

function racerAt(r, t) {
  var tt = Math.min(t, r.tEnd)
  var v = r.a * tt
  // per kilogram: translational ½v², rotational ½βv²
  return { d: 0.5 * r.a * tt * tt, v: v, kTrans: 0.5 * v * v, kRot: 0.5 * r.beta * v * v, done: t >= r.tEnd }
}

// ───────────────────────── Block lowered into water ─────────────────────────
// A cube of side 0.2 m hangs from a spring scale and is lowered at a steady
// 0.1 m/s into a deep tank. FB = ρfluid·g·(submerged volume). If FB can
// reach the weight, the block floats at depth side·ρobject/ρfluid and the
// string goes slack (the scale reads 0) as the hand keeps lowering.

var CUBE = 0.2
var LOWER_SPEED = 0.1
var LOWER_START = 0.15

function cube(rhoObj, rhoFluid) {
  var V = CUBE * CUBE * CUBE
  var W = rhoObj * G * V
  var floats = rhoObj < rhoFluid
  return { rhoObj: rhoObj, rhoFluid: rhoFluid, V: V, W: W, floats: floats, floatDepth: floats ? CUBE * rhoObj / rhoFluid : CUBE }
}

function cubeAt(cb, t) {
  var handDepth = LOWER_SPEED * t - LOWER_START       // depth of the block's bottom if the string were taut
  var sub = clamp(handDepth, 0, CUBE)
  var slack = false
  if (cb.floats && sub > cb.floatDepth) { sub = cb.floatDepth; slack = true }
  var fb = cb.rhoFluid * G * CUBE * CUBE * sub
  var bottom = slack ? cb.floatDepth : handDepth
  return { bottom: bottom, hand: handDepth, sub: sub, fb: fb, scale: slack ? 0 : Math.max(0, cb.W - fb), slack: slack }
}
