# Notice

**Course content.** `data/` is generated from the AP Physics 1 course in
[AceAP](https://github.com/levihgibbons/aceAP) by levihgibbons (commit `6447ddc`,
`content/courses/physics-1`): lessons, questions, hints, worked solutions, misconception
notes and practice sets. AceAP describes this content as original, AI-assisted and
machine-validated, with human subject-matter review still pending. The AceAP repository
does not carry a licence (as of that commit). Its author approved building this Omarchy
plugin on AceAP (December 2026); the terms for the content itself remain the author's to set.

**Code.** `Tutor.js` ports AceAP's grader (`src/modules/assessments/grading.ts`,
`math.ts`) and mastery engine (`src/modules/mastery/`, specified in
`docs/MASTERY_ENGINE.md`), with the same default policy. The expression reader is
rewritten as a small whitelist parser in place of mathjs. `MotionLab.qml` redraws
AceAP's kinematics simulation. The rest is new and MIT licensed (see LICENSE).

**Trademarks.** AP® and Advanced Placement® are registered trademarks of College Board,
which is not affiliated with, and does not endorse, this project or AceAP. College
Board material is used only as an alignment reference (course and unit names).
