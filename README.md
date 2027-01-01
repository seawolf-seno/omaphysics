# Omaphysics

An AP Physics 1 tutor that lives in the Omarchy bar. Click the atom and you get one
next step (a review that is due, the next lesson, or practice for a topic you have
read), the eight units, a formula sheet and a mastery map. Everything runs offline
inside the Omarchy shell; nothing is sent anywhere.

![The home view beside the energy lab](preview.png)

Built on **[AceAP](https://github.com/levihgibbons/aceAP)** by levihgibbons: all 88
lessons, 1,573 questions and 163 practice sets are AceAP's AP Physics 1 course, and the
grader and mastery engine are ports of AceAP's. See [NOTICE.md](NOTICE.md).

## What a student gets

- **Lessons** block by block: explanations, formulas, worked examples that open one
  step at a time, live "check yourself" questions, summaries, and the Motion Lab
  (a cart, an x–t graph and a v–t graph you can run and scrub).
- **Simulations with live graphs**, at least one in every unit, sixteen lessons in all,
  each starting with *predict first*: the student picks the graph or answer they expect,
  watches, then sees why. They target the ideas students find hardest:
  - Unit 1: a projectile drawn to scale, with vx and vy arrows and shadow dots
  - Unit 2: a pushed box with a live free-body diagram (steady speed needs no net force;
    static friction matches the push)
  - Unit 3: a cart in a bowl with energy bars (kinetic, potential, thermal, total)
  - Unit 4: two carts colliding, with momentum bars and mirror-image force curves
  - Unit 5: two rotors spun up by hanging weights (rotational inertia grows as r²)
  - Unit 6: a ramp race of a block, sphere, cylinder, hollow sphere and hoop
  - Unit 7: a mass on a spring with x, v and a stacked on one time axis
  - Unit 8: a block lowered into water on a spring scale, beside the water it displaces

  Sliders, a time scrubber and slow motion; nothing plays on its own.
- **Practice that tutors.** Topic exercises draw five questions from a pool of nine
  (questions you haven't seen first, then ones you missed, spread across problem
  types). Hints come one at a time. A wrong first answer gets the reason it is wrong
  (the distractor's rationale or the misconception it points to) and a second try;
  then the answer and the worked solution. Number answers accept `25/2`, `2*sqrt(3)`,
  `3.0e8`; expression answers are checked for equivalence, so `v^2/(2g)` and
  `0.5*v*v/g` both count.
- **How an answer was checked**, shown once it is answered. So far Lean, a proof checker, has
  proved 39 of the 1,573 answers from their physics equations; physics teachers still need to
  confirm that the equations fit the questions, in
  [omaphysics-proofs](https://github.com/seawolf-seno/omaphysics-proofs).
- **Quizzes and unit tests** with no help and results at the end, listing what was
  missed with each worked solution.
- **A mastery map** with AceAP's levels (Developing, Approaching, Proficient,
  Mastered). Levels come only from answers: varied, independent, correct answers raise
  them; hints and solutions count for much less; repeating one question can't fake it.
  Skills that were Proficient come back for review after 3, 7, 16, 35 and 75 days, and
  the bar shows how many are due.
- **A practice record for the teacher.** "Save my practice record for my teacher" writes
  which questions were answered and how much help was used (nothing typed) to
  `~/Documents/omaphysics/`. The teacher merges it with AceAP practice and gets suggested
  levels per objective to review; see [docs/mastery-sync.md](docs/mastery-sync.md).

No AI. AceAP's "ask the tutor" prompts appear as questions to talk over with a
classmate or teacher.

## Keys

| Where | Keys |
|---|---|
| Lists | `↑` `↓` (or `j` `k`) move · `Enter` or `→` open · `Esc` or `←` back · `N` next step · `F` formula sheet · `M` mastery map · `G` home |
| Practice | `A`–`F` or `1`–`9` choose · `Enter` check / next · `?` hint · `S` solution · `Esc` leaves the answer box |

`omarchy-shell seawolf.omaphysics toggle` opens or closes it (bind it to a key in Hyprland).

## Install

```bash
omarchy plugin add https://github.com/seawolf-seno/omaphysics.git --enable
```

This clones the plugin into `~/.config/omarchy/plugins/seawolf.omaphysics` and puts the
atom on the bar. `omarchy plugin update seawolf.omaphysics` fetches a newer version.

From a checkout, `./install.sh` copies just the runtime files to the same folder and puts
the atom on the bar (`--no-bar` leaves the bar alone). It validates the new copy before
swapping it in, runs one install at a time, and refuses to replace a git install or a
folder that isn't Omaphysics.

**Dependencies:** none beyond Omarchy and its shell. `install.sh` also needs `rsync` and `jq`; the
tests and tools under Develop need Node.

**What it writes:** progress goes to `~/.local/state/omaphysics/progress.json` (only the
answers and which lessons were read; levels are recomputed from them), and a practice
record goes to `~/Documents/omaphysics/` only when the student asks for one. If the progress
file is damaged or from another version, the original is copied beside it before anything new
is saved; if it can't be read or copied, nothing is saved over it and the panel says so. It changes no
other configuration and uses no network.

## Remove

```bash
omarchy plugin remove seawolf.omaphysics
```

Progress and saved practice records stay. To delete those too:

```bash
rm -r ~/.local/state/omaphysics     # answers and lessons read
rm -r ~/Documents/omaphysics        # practice records saved for a teacher
```

## License

The plugin's code is MIT ([LICENSE](LICENSE)). The course content in `data/` comes from
AceAP and is used with its author's approval; it is not covered by the MIT license, and its
terms are the author's to set. See [NOTICE.md](NOTICE.md).

## Develop

```bash
node --test test/                       # grader, expression reader, mastery engine, renderer (every answer key in the course is checked)
node tools/mastery-sync.mjs --report report.md practice-*.jsonl   # merge practice records into suggested objective levels
preview/look.sh /tmp/shots              # screenshots of every view in the current theme (fictional progress, scratch state folder)
node --import ./tools/register.mjs tools/build-content.mjs ../aceAP   # rebuild data/ from an AceAP checkout
```

| File | What it is |
|---|---|
| `BarWidget.qml` | the atom in the bar, with the review count |
| `Panel.qml` | navigation, the course and progress files, home/unit/formula/map views |
| `ProgressStore.qml` | loading and saving progress without losing it (tested on real files) |
| `LessonView.qml`, `PracticeView.qml`, `QuestionCard.qml`, `MotionLab.qml` | the lesson reader, a practice set, one tutored question, the simulation |
| `SimFrame.qml`, `*Lab.qml` (except `MotionLab.qml`), `MiniGraph.qml` | Omaphysics' own simulations: the shared frame (predict first, controls, sliders), the eight labs, the sketches on prediction choices |
| `Sims.js`, `Plot.js` | the simulations' physics (tested in Node) and their drawing helpers |
| `tools/mastery-sync.mjs`, `content/ap1-objective-map.json`, `docs/mastery-sync.md` | merging practice records from Omaphysics and AceAP into suggested levels; the draft skill-to-objective map |
| `data/checks.json`, `tools/import-checks.mjs` | which answers have been checked, from omaphysics-proofs |
| `docs/lean-plan.md` | the plan for checking the physics, our claims and the grader with Lean |
| `content/sims.json` | which lesson gets which simulation, with its prediction question; ours, not AceAP's |
| `Tutor.js` | grading, the safe expression reader, the mastery engine, practice draws, next step |
| `tools/render.mjs` | AceAP Markdown and LaTeX → the small HTML subset Qt draws, escaped first |
| `data/` | the generated course (do not edit by hand; rebuild it) |

The course content is rendered to RichText at build time from escaped source with a
fixed tag list (`p h3 ul ol li table tr td th b i sub sup code br`, no images or
links), and `test/render.test.mjs` checks every string. Saved progress is read back
defensively. The expression reader is a whitelist parser: nothing typed is ever run
as code.
