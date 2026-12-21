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
