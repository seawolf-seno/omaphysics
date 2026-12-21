import { test } from "node:test";
import assert from "node:assert/strict";
import { load } from "./load-lib.mjs";

const S = load("Sims.js");
const near = (a, b, tol, msg) => assert.ok(Math.abs(a - b) <= tol, `${msg ?? ""} ${a} vs ${b}`);

test("projectile: textbook range, peak and symmetry", () => {
  const p = S.projectile(20, 45, 0);
  near(p.range, (20 * 20) / 9.8, 1e-9, "range v²/g at 45°");
  near(p.maxHeight, (20 * 20 * 0.5) / (2 * 9.8), 1e-9, "peak");
  near(p.tTop * 2, p.tFlight, 1e-9, "up time = down time on level ground");
  near(S.projectileAt(p, p.tFlight).y, 0, 1e-9, "lands at y = 0");
  near(S.projectileAt(p, p.tTop).vy, 0, 1e-9, "vy = 0 at the top");
  // Complementary angles land together over level ground.
  near(S.projectile(20, 30, 0).range, S.projectile(20, 60, 0).range, 1e-9, "30° and 60°");
  // vx never changes.
  assert.equal(S.projectileAt(p, 0).vx, S.projectileAt(p, 1.7).vx);
});

test("projectile: horizontal launch falls like a dropped ball", () => {
  const fast = S.projectile(12, 0, 10), dropped = S.projectile(0, 0, 10);
  near(fast.tFlight, Math.sqrt((2 * 10) / 9.8), 1e-9);
  near(fast.tFlight, dropped.tFlight, 1e-12, "same time in the air");
  assert.equal(dropped.range, 0);
  near(S.projectile(24, 0, 10).range, 2 * fast.range, 1e-9, "twice the speed, twice as far");
});

test("cart: no friction conserves energy and returns to its height", () => {
  const run = S.cartRun(4, 2, 0, 10);
  assert.equal(run.length, 601);
  const e0 = run[0].total;
  near(e0, 2 * 9.8 * 4, 1e-6, "starts with mgh");
  for (const s of run) near(s.total, e0, e0 * 0.002, `total at t=${s.t}`);
  for (const s of run) assert.equal(s.eth, 0);
  const maxY = Math.max(...run.slice(60).map((s) => s.y));
  near(maxY, 4, 0.02, "reaches the release height on the far side");
  const bottom = run.reduce((a, s) => (s.y < a.y ? s : a));
  near(bottom.speed, Math.sqrt(2 * 9.8 * 4), 0.05, "speed at the bottom √(2gh)");
});

test("cart: mass changes the energies, not the motion", () => {
  const light = S.cartRun(3, 1, 0, 6), heavy = S.cartRun(3, 5, 0, 6);
  for (let i = 0; i < light.length; i += 30) {
    near(light[i].x, heavy[i].x, 1e-9);
    near(heavy[i].k, 5 * light[i].k, 1e-6);
  }
});

test("cart: friction turns mechanical energy into thermal, total kept", () => {
  const run = S.cartRun(4, 2, 0.1, 10);
  const e0 = run[0].total;
  for (const s of run) near(s.total, e0, e0 * 0.003, `total at t=${s.t}`);
  for (let i = 1; i < run.length; i++) assert.ok(run[i].mech <= run[i - 1].mech + 1e-6, "mechanical energy never grows");
  assert.ok(run.at(-1).eth > 0.3 * e0, "a good share is thermal by the end");
  // It ends up resting near the bottom, never beyond the walls.
  for (const s of run) assert.ok(s.y <= 4 + 1e-6);
});

test("spring: period, phase and energy", () => {
  const s = S.spring(0.2, 1, 40);
  near(s.period, 2 * Math.PI * Math.sqrt(1 / 40), 1e-12);
  near(S.spring(0.2, 4, 40).period, 2 * s.period, 1e-12, "4× mass, 2× period");
  near(S.spring(0.1, 1, 40).period, s.period, 1e-12, "amplitude doesn't change T");
  const start = S.springAt(s, 0);
  near(start.x, 0.2, 1e-12); near(start.v, 0, 1e-12); near(start.a, -40 * 0.2, 1e-12);
  const quarter = S.springAt(s, s.period / 4);
  near(quarter.x, 0, 1e-12); assert.ok(quarter.v < 0, "moving back toward x = 0, the negative direction");
  near(Math.abs(quarter.v), 0.2 * s.omega, 1e-12, "fastest at equilibrium");
  for (let t = 0; t < 2 * s.period; t += 0.01) near(S.springAt(s, t).k + S.springAt(s, t).u, s.energy, 1e-12);
});

test("graph scales round up to tidy numbers", () => {
  const P = load("Plot.js");
  assert.equal(P.niceCeil(84.67), 100);
  assert.equal(P.niceCeil(78.4 * 1.04), 100);
  assert.equal(P.niceCeil(13.17), 15);
  assert.equal(P.niceCeil(0.23), 0.25);
  assert.equal(P.niceCeil(9.2), 10);
  assert.equal(P.niceCeil(2), 2);
  for (const s of P.SHAPES) for (let u = 0; u <= 1; u += 0.05) assert.ok(Math.abs(P.shape(s, u)) <= 1, s);
});

test("box: zero net force keeps the speed; static friction matches the push", () => {
  const cruise = S.box(19.6, 10, 0.2, 3);
  for (const t of [0, 1, 3, 5]) near(S.boxAt(cruise, t).v, 3, 1e-9, "constant velocity");
  const weak = S.box(10, 10, 0.2, 3);
  assert.ok(weak.tStop > 0);
  near(S.boxAt(weak, weak.tStop + 1).v, 0, 1e-12, "stops and stays stopped");
  near(S.boxAt(weak, weak.tStop + 1).friction, -10, 1e-12, "then static friction equals the push");
  const resting = S.box(30, 10, 0.3, 0);
  near(S.boxAt(resting, 2).friction, -30, 1e-12); near(S.boxAt(resting, 2).x, 0, 1e-12);
  const breaks = S.box(45, 10, 0.3, 0);
  near(S.boxAt(breaks, 1).a, (45 - 0.3 * 10 * 9.8) / 10, 1e-12, "kinetic friction once sliding");
  near(breaks.fsMax, 0.4 * 10 * 9.8, 1e-9);
});

test("collision: momentum conserved, textbook elastic and sticky results", () => {
  for (const e of [1, 0.5, 0]) {
    const run = S.collisionRun(2, 1, 3, 0, e, 1.4);
    const p0 = run[0].p1 + run[0].p2;
    for (const s of run) near(s.p1 + s.p2, p0, 1e-9, `momentum e=${e}`);
    const end = run.at(-1);
    if (e === 1) { near(end.v1, 1, 0.01, "elastic v1"); near(end.v2, 4, 0.01, "elastic v2"); near(end.k1 + end.k2, 9, 0.02, "KE kept"); }
    if (e === 0) { near(end.v1, 2, 1e-9); near(end.v2, 2, 1e-9); near(end.k1 + end.k2, 6, 1e-6, "a third of 9 J gone"); }
    if (e === 0.5) { near(end.v2 - end.v1, 0.5 * 3, 0.25, "separates at about e × approach speed"); assert.ok(end.k1 + end.k2 < 9 && end.k1 + end.k2 > 6, "between sticky and elastic"); }
    assert.ok(Math.max(...run.map((s) => s.f)) > 0, "they touch");
  }
});

test("rotors: I grows as r², torque sets α", () => {
  const a = S.rotor(0.1, 0.2), b = S.rotor(0.2, 0.2);
  near(b.I - S.ROTOR_I0, 4 * (a.I - S.ROTOR_I0), 1e-12, "masses' part ×4");
  assert.ok(a.alpha / b.alpha > 3.5 && a.alpha / b.alpha < 4, "nearly four times faster");
  const c = S.rotor(0.15, 0.1), d = S.rotor(0.15, 0.2);
  assert.ok(Math.abs(d.alpha / c.alpha - 2) < 0.01, "double the weight, about double α");
  // Energy: weight's lost PE = rotor KE + weight KE while attached
  const t = a.tOut * 0.7, s = S.rotorAt(a, t);
  near(0.2 * 9.8 * s.drop, 0.5 * a.I * s.omega ** 2 + 0.5 * 0.2 * (s.omega * S.ROTOR_AXLE) ** 2, 1e-9);
});

test("ramp race: order by β, independent of mass and radius", () => {
  const times = S.RACERS.map((r) => S.racer(r.beta, 1, 30).tEnd);
  for (let i = 1; i < times.length; i++) assert.ok(times[i] > times[i - 1], "block, sphere, cylinder, shell, hoop");
  const sph = S.racer(0.4, 1, 30);
  near(sph.vEnd, Math.sqrt((10 / 7) * 9.8 * 1), 1e-12, "v = √(10gh/7)");
  const end = S.racerAt(sph, sph.tEnd);
  near(end.kRot / (end.kRot + end.kTrans), 2 / 7, 1e-12, "2/7 of a sphere's KE is rotational");
  near(end.kRot + end.kTrans, 9.8 * 1, 1e-9, "all of gh per kilogram");
});

test("buoyancy: grows while going under, then constant; floaters float", () => {
  const rock = S.cube(2500, 1000);
  const half = S.cubeAt(rock, (S.LOWER_START + 0.1) / S.LOWER_SPEED);
  near(half.fb, 1000 * 9.8 * 0.2 * 0.2 * 0.1, 1e-9);
  const under = S.cubeAt(rock, (S.LOWER_START + 0.3) / S.LOWER_SPEED), deeper = S.cubeAt(rock, (S.LOWER_START + 0.6) / S.LOWER_SPEED);
  near(under.fb, 78.4, 1e-9); near(deeper.fb, under.fb, 1e-12, "depth doesn't matter once under");
  near(under.scale, 196 - 78.4, 1e-9);
  const wood = S.cube(600, 1000);
  const floating = S.cubeAt(wood, 5);
  assert.ok(floating.slack); near(floating.scale, 0, 0); near(floating.fb, wood.W, 1e-9, "FB = W when floating");
  near(floating.sub / S.CUBE, 0.6, 1e-12, "60% under");
});
