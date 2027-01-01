# Plan: checking Omaphysics with Lean

Status: started 2026-12-28 in [omaphysics-proofs](https://github.com/seawolf-seno/omaphysics-proofs).
Steps 0 to 2 are done. Of the 40 pilot questions, 39 are proved and 1 needs a teacher's
judgment. No teacher has signed any off yet. Not yet built: worked-solution steps, units,
the shared law library, the formula sheet, the simulations and the code.

First written 2026-12-21 for the simulations and the grader. Rewritten 2026-12-28 to cover
**every question and worked solution**, which the first version left out.

## The goal

For each of the 1,573 questions, anyone can look up one of these, and it stays true after
every content update:

| State | Meaning |
|---|---|
| **Confirmed** | Proved, and two teachers (at least one known to the maintainers) agreed that the equations fit the question |
| **Proved** | Lean checked the answer key and the listed wrong answers against the equations; waiting for teachers |
| **Reviewed** | Lean can't settle it, so two teachers read it; recorded with their GitHub names and date |
| **Stale** | It was proved or reviewed, and the question has changed since |
| **Open** | Not checked yet |
| **Disputed** | The check disagrees with the key; reported to AceAP |

The report always gives the counts separately. It never adds "proved" and "reviewed"
into one "verified" number.

## What Lean can and cannot do here

Lean proves that an answer follows from a set of laws and given values. It can't read
English, so it can't tell whether we turned the question into the right laws and values. A
perfect proof of the wrong model is still wrong. So each question needs two checks: Lean
checks the mathematics, and a person checks the translation. The plan below makes that
second check small and quick.

Lean also can't judge whether an explanation is clear, whether a hint helps, or whether a
picture is drawn right. Those stay with a teacher.

## What there is to check

Counted from `data/` (AceAP @6447ddc) on 2026-12-28:

| Type | Count | What can be proved |
|---|---|---|
| Numeric | 832 | The key is within tolerance of the exact answer; each listed wrong answer is outside it |
| Expression | 80 | The key equals the derived formula on its whole domain; each listed wrong formula differs |
| Multiple choice | 519 | Depends on the question (below) |
| Select all | 129 | Depends on the question (below) |
| Ordering, matching | 13 | Orderings of computed values, yes; matching words to meanings, no |

So 912 questions (58%) have an answer that can be stated exactly. Of the 832 numeric ones,
392 show only arithmetic; the other 440 show an angle, a root or π, which need proved bounds.
There are 923 listed wrong answers (825 numeric, 98 expression) and 84 formulas on the
formula sheet.

The 648 choice questions, sorted by a rough text search and not yet by reading them:

| Choices | Count | Likely route |
|---|---|---|
| Mostly bare numbers | 76 | Prove, like a numeric question |
| Mention numbers or symbols | 152 | Mostly provable, some words to review |
| Numbers only in the question | 97 | Mixed |
| No numbers at all | 323 | Some are provable comparisons ("the pendulum's period does not depend on its mass"); definitions and graph descriptions go to a teacher |

One check needed no Lean: all 832 numeric keys match a number in their own worked solution,
within tolerance, once powers of ten in the asked-for unit are allowed for. The keys and
solutions are consistent. That doesn't make them right: a key and its solution can share a
mistake.

## How one question is checked

Four pieces, and only the second is written by hand:

1. **Facts, generated.** A script turns the key, tolerance and wrong answers from
   `data/unit-N.json` into exact fractions in Lean, with a fingerprint (hash) of the
   question's prompt, choices, key and solution. Nobody retypes a number.
2. **The model, written once.** The givens, the laws used and the unknown, with one
   plain-English line. The laws come from a shared library, never from the question's own
   solution.
3. **The proof.** Lean shows that the laws have a solution, that every solution is within
   tolerance of the key, and that the wrong answers aren't. The first part matters: without
   it, contradictory givens would "prove" anything.
4. **The sign-off.** A teacher sees the question beside the plain-English line and agrees or
   not. They don't need to read Lean.

A sketch for `physics-1.q.u2.appw-11` (8.0 kg box, elevator speeding up downward at
2.5 m/s², find the normal force; key 58.4 N within 2%). The real form is in the proofs
repo's README:

```lean
/-- Up is positive. The floor pushes up with N, gravity pulls down with m g,
    and the box accelerates downward at 2.5 m/s². -/
def Model (N : ℝ) : Prop := Newton2 (forces := [N, -(8.0 * g)]) (m := 8.0) (a := -2.5)

theorem solvable : ∃ N, Model N
theorem key_ok   : ∀ N, Model N → Within Facts.appw_11.tol N Facts.appw_11.key
theorem wrong_ok : ∀ N, Model N → ∀ w ∈ Facts.appw_11.wrong, ¬ Within Facts.appw_11.tol w N
```

**Worked solutions** get two checks. Every numerical step (`8.0(9.8 − 2.5) = 58.4`) is
extracted by the script and checked in Lean; a rounded value must be right to its last
printed digit. The solutions hold 4,584 `=` and `≈` signs, which is the size of that job,
though not every one is a numerical step. Symbolic steps
(`½kA² = ½mv² ⇒ v = A√(k/m)`) become small lemmas in the model file. The prose between
steps goes to the teacher.

**Choice questions** get one statement per choice. Lean proves the keyed choices true and
every other choice false, by a counterexample if it only claims to hold "always". If even one
choice can't be stated, the question is "reviewed", with whatever was proved listed.

### Guards against a wrong model

- Every number in the prompt must appear in the model's givens or be listed as unused.
- Units: each law carries its dimensions, and the script rejects a model whose units don't
  match the question's.
- Models are drafted from the prompt alone, without the key or solution in view. When a
  blind model and the key agree, that is real evidence. When they don't, someone looks.
- CI refuses `sorry`, `native_decide`, and any axiom beyond Lean's standard three
  (`propext`, `Classical.choice`, `Quot.sound`).
- A few deliberately wrong keys sit in the tests, and the build must reject each one.

AI may draft models and proofs on the teacher's side. That is safe because Lean checks the
proof and a teacher checks the model. The plugin itself stays free of AI. Expect drafts to
need work: on a 2025 benchmark of harder college and competition physics in Lean, the best
general model tested proved 35% ([Lean4Physics](https://arxiv.org/abs/2510.26094)).

## The law library

One file per AP unit: kinematics; forces; energy; momentum; torque; rotational energy and
angular momentum; oscillations; fluids. Each of the 84 formulas is either a definition, a law
we assume, or a theorem proved from those, and is labeled as such. The course's conventions
live there once: SI units, g = 9.8 m/s², up positive, no air resistance.

Build on Lean 4 with [Mathlib](https://github.com/leanprover-community/mathlib4), both at
v4.37.1 today. [Physlib](https://github.com/leanprover-community/physlib) (Apache-2.0, active,
same Lean version) already has units and the harmonic oscillator. Try it in step 0 for units
and unit 7, and use it only if it keeps the build quick. We found no existing project that
checks a high-school question bank.

## When the content changes

This is where the work pays off. Building from a newer AceAP commit reruns the fingerprints:

| Change | What happens |
|---|---|
| Nothing in the question | Still proved; no work |
| Key, tolerance or a wrong answer | The facts regenerate and Lean rechecks; a bad key fails the build |
| A number in the prompt | Stale: update the givens, the same proof usually still works |
| Wording only | Stale for the teacher's sign-off; the proof stands |
| A new question | Open, and listed |

One command, `check`, prints the counts and everything that isn't proved or reviewed. A
release rule can follow later: no release with a disputed question, or with more open ones
than the last.

A disagreement is reported to AceAP's repository with the question id and the working.
`data/` is never edited by hand. Where our reading may be the mistake, say so.

## Where it lives

**In a separate public repo, `omaphysics-proofs`**, pinned to an Omaphysics commit.
Two reasons. Installing a plugin copies its whole repo, and students don't need the proofs.
And the marketplace verifies one exact commit, so frequent proof commits here would leave the
listing marked as not verified. Results return as one small generated file
(`node tools/import-checks.mjs` writes `data/checks.json`), and only for questions that
haven't changed since. Once a student has answered, the tutor says how that answer was checked.

## The simulations and the code

These three layers are unchanged from the first version of the plan. The proofs in layer 1
share the law library above.

### Layer 1: the physics behind each simulation

One Lean file per simulation:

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

### Layer 2: every claim we wrote

Each placement in `content/sims.json` lists the claims in its text, for example "29.4 N",
"3.7 times", "60% under", "4.4 m/s at the bottom". Each claim gets:

- an `id` in a new `claims` array in that placement, with the Lean theorem name;
- a Lean check that the number follows from the placement's own `params` (with `norm_num`,
  or `Real.sqrt` bounds for rounded values: `4.3 < √(2·9.8·1) < 4.5`).

`tools/build-content.mjs` then refuses a placement whose text has a number with no claim,
and CI fails if a named theorem is missing. A number added later can't skip the check.

### Layer 3: the code agrees with the models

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

## Steps

| Step | Work | Done when |
|---|---|---|
| 0 | Install `elan`, make the Lean project, fetch Mathlib's cache (several gigabytes), CI | An empty project builds here and in CI |
| 1 | The generator: facts, fingerprints, numerical steps, the `check` report | All 1,573 questions listed as open; a planted wrong key fails |
| 2 | **Pilot: 40 questions**, across all 8 units and every type, with the laws they need | The report shows results, minutes per question for drafting and for sign-off, and how many choice questions can be proved |
| 3 | seno decides from the pilot: go on, narrow it, or change the method | Decision in the status log |
| 4 | Numeric and expression questions, one unit at a time (unit 1 first) | Each unit: every one proved or disputed |
| 5 | Numerical steps in all worked solutions; then symbolic steps | Report covers solutions separately from keys |
| 6 | Choice, ordering and matching questions; the rest go to the teacher's list | No question is open |
| 7 | Simulations: layers 1 and 2 | Build refuses an unchecked number |
| 8 | Layer 3: golden values, grader, expression reader, escaping | Proved; the README links the theorems |

Per unit, numeric plus expression questions: 169, 116, 117, 102, 120, 106, 92, 90.

Step 2 comes before any promise about the total. The teacher's reading is likely to be the
slow part: at one minute a question, all 1,573 take about 26 hours. The pilot measures the
real figure. The sign-offs can be shared between physics teachers.

Each step gets a status-log line that says what is proved and what is only planned.

## Pilot result (2026-12-28)

An even draw, 5 per unit: 3 numeric, 1 expression, 1 multiple choice.

| Type | Drawn | Proved |
|---|---|---|
| Numeric | 24 | 24 |
| Expression | 8 | 8 |
| Multiple choice | 8 | 7; the other is a sign convention |

No key was found wrong. Two limits: the models were drafted by AI that had seen the keys and
solutions, not blind as planned above, so agreement is weaker evidence; and the draw has no
select-all, ordering or matching questions. Sign-off time isn't measured yet.

## Decisions

1. Separate public repo: yes (seno, 2026-12-28).
2. Students see which answers are checked: yes (seno, 2026-12-28).
3. Any physics teacher can review on a web page; two must agree. Open: who is the second
   known reviewer?
4. Students can show mastery by finding the wrong line in a model. Open: seno's review of the
   draft rules in the proofs repo, `docs/class-sets.md`.
5. After the first sign-offs: go on to unit 1, or change the method?
