# Plan: checking Omaphysics with Lean

Status: a plan, not started (2026-12-21). Lean is not installed on the build machine yet.

## Why Lean, and what it can and cannot do

The plugin's tests check examples. Lean (Lean 4 with Mathlib) checks proofs that hold for
every input. That gives a teacher, or a student who wonders whether the tutor is right,
something stronger than "the tests pass". It also keeps us honest about every number we
wrote into a simulation's reveal text.

Lean checks mathematics, not pixels or JavaScript. So the plan has three layers, and each
one says plainly what it proves:

| Layer | What it checks | How |
|---|---|---|
| 1. The physics | The formulas each simulation is built on are consequences of the AP Physics 1 laws they claim to show | Theorems over the real numbers (`ℝ`) in Mathlib |
| 2. Our claims | Every number and comparison in `content/sims.json` (questions, reveals, "Things to try") | One `theorem` or `norm_num` check per claim, linked from the claim |
| 3. The code | `Sims.js`, `Tutor.js` and `tools/render.mjs` agree with the Lean models | Lean definitions that run (`#eval`), golden values compared in `node --test`; proofs about the grader's and renderer's logic |

What stays outside Lean: that QML draws the right picture (`preview/look.sh` and a teacher's
eyes), that floating-point JavaScript matches real-number maths exactly (layer 3 compares
within stated tolerances), and whether a lesson teaches well (a teacher's review).

## Layer 1: the physics behind each simulation

One Lean file per simulation, under `lean/Omaphysics/`:

| Simulation | Theorems |
|---|---|
| Projectile (`Sims.projectile`) | From `x = v₀cosθ·t`, `y = h₀ + v₀sinθ·t − ½gt²`: time to the top, peak height, range on level ground `v₀² sin 2θ / g`; launches at θ and 90° − θ land together; `vx` constant; `vy` linear with slope −g |
| Push (`Sims.box`) | Net force zero ⇒ velocity constant; a stopped box stays stopped when `F ≤ μs·m·g`; while sliding, `a = (F − μk·m·g)/m` |
| Energy bowl (`Sims.cartRun`) | With no friction, K + U is constant along any path, so the cart returns to its release height and its bottom speed is `√(2gh)`; mass cancels from the motion; with friction, mechanical energy never increases and K + U + thermal stays constant |
| Collision (`Sims.collisionRun`) | Equal and opposite forces ⇒ total momentum constant; the 1D elastic formulas conserve momentum and kinetic energy; a perfectly inelastic collision keeps the fraction `m₁/(m₁+m₂)` of KE when cart 2 starts at rest (the "9 J to 6 J" claim) |
| Rotors (`Sims.rotor`) | `I = Σ m r²`; doubling r multiplies a point mass's share by 4; `α = mgR/(I + mR²)` from τ = Iα plus the falling weight's F = ma; the energy balance used in the test |
| Ramp race (`Sims.racer`) | Rolling without slipping with `I = βMR²` gives `a = g sinθ/(1+β)` and `v = √(2gh/(1+β))`; the finish time increases with β (so the order is block, solid sphere, cylinder, hollow sphere, hoop), with no M or R in it; the rotational share of KE is `β/(1+β)` (2/7 for a solid sphere) |
| Spring (`Sims.spring`) | `x = A cos ωt` solves `m x'' = −k x` when `ω² = k/m`; ½kx² + ½mv² is constant; `T = 2π√(m/k)`, so four times the mass doubles T |
| Buoyancy (`Sims.cubeAt`) | `F_B = ρ_fluid·g·V_sub` does not depend on depth once submerged (the pressure difference across the cube's top and bottom is constant); a floating cube is submerged to the fraction `ρ_obj/ρ_fluid`, where `F_B = W` |

Two simplifications get their own stated assumptions in Lean rather than being hidden. The
first is that the bowl's friction ignores the normal force from the curve (`μ m g cos θ`).
The second is that the collision's one-way bumper comes out a little bouncier than the
nominal restitution.

## Layer 2: every claim we wrote

Each placement in `content/sims.json` lists the claims in its text, for example "29.4 N",
"3.7 times", "60% under", "4.4 m/s at the bottom". Each claim gets:

- an `id` in a new `claims` array in that placement, with the Lean theorem name;
- a Lean check that the number follows from the placement's own `params` (with `norm_num`,
  or `Real.sqrt` bounds for rounded values: `4.3 < √(2·9.8·1) < 4.5`).

`tools/build-content.mjs` then refuses a placement whose text has a number with no claim,
and CI fails if a named theorem is missing. A number added later can't skip the check.

## Layer 3: the code agrees with the models

1. **Golden values.** Lean definitions of the closed forms (over `Float` for running and
   over `ℝ` for proving, with a lemma tying the two together on rationals). `lake exe golden`
   writes `test/golden/*.json` for a grid of inputs. `test/sims.test.mjs` compares `Sims.js`
   against it: closed forms to 1e-9, and the time-stepped runs (cart, collision) within the
   tolerances the tests already state.
2. **The grader (`Tutor.js`).** Model `grade` for numeric answers in Lean and prove that an
   answer within the question's stated `abs`/`rel` tolerance is marked right and one outside
   it is marked wrong. Model the expression reader's grammar (`tokenize`, `parseTokens`) and
   prove it accepts only numbers, the listed variables, `+ − × ÷ ^`, parentheses and the
   whitelisted functions, so nothing typed can name anything else. Prove the mastery levels
   (`levelFor`) only move as the course's rules say: evidence only raises a level through the
   stated thresholds.
3. **The renderer (`tools/render.mjs`).** Prove the escape function maps every string to one
   with no `<`, `>`, `&` or quote left unescaped, so a tag can only ever come from the fixed
   list the renderer emits itself. This is the safety claim `test/render.test.mjs` checks
   today by example.
4. **AceAP's answer keys.** Out of scope for proofs: there are 1,573 questions. Sample them
   instead. Write Lean checks for the numeric answer of 2 questions per lesson, chosen by a
   seeded draw, and report any disagreement to the AceAP repository's author rather than
   changing their content here.

## Steps

| Step | Work | Done when |
|---|---|---|
| 0 | Install `elan` (user level), make `lean/` a Lake project pinned to a Lean and Mathlib release, fetch the Mathlib cache | `lake build` passes on an empty file, on this machine and in a GitHub Action |
| 1 | Layer 1 for the spring and the projectile (the formulas are short, which suits a first proof) | Theorems proved, no `sorry`; CI fails on any `sorry` |
| 2 | Layer 1 for the other six simulations | All eight files proved |
| 3 | Layer 2: claims in `sims.json`, the build check, one theorem per claim | Build refuses an unchecked number |
| 4 | Layer 3.1: golden values compared in `node --test` | Node tests read Lean's output |
| 5 | Layer 3.2 and 3.3: grader tolerance, expression grammar, escaping | Proved; the README's safety paragraph links the theorems |
| 6 | Layer 3.4: sampled AceAP answer keys | A report in `docs/`; nothing in `data/` edited by hand |

Each step is its own commit and status-log line. Report in the status log which steps are
proved and which are only planned. Mathlib's cache needs several gigabytes of disk and a
first download. The Lean files need no network after that.

## Who checks the checker

The Lean statements are written by us, so a wrong statement could be proved perfectly. Each
theorem's statement gets a plain-English line above it. A physics teacher reads those lines
(not the proofs), the same way they review the lessons.
