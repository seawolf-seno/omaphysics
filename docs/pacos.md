# Omaphysics in pacos and the other blocks

Changes other repos would need. Nothing here is done yet; each belongs in its own repo.

## pacos

- **Persist progress.** Student homes are rebuilt at login. Add
  `.local/state/omaphysics/` to `packages/pacos/student/writable` so answers survive.
- **Turn it on by role.** Ship the runtime files (`./install.sh` copies exactly those)
  into the student skeleton's `~/.config/omarchy/plugins/seawolf.omaphysics/` and add it
  to the bar layout for students in AP Physics 1 (and Physics, if wanted). It needs no
  network, no AI and no privileges.
- **Packaging.** A PKGBUILD could install the same files to a system plugin path once
  Omarchy supports one; until then the skeleton copy is the simplest route.

## OmaMastery

AceAP's levels are not OmaMastery's (Not yet → Developing → Proficient → Extending).
A suggested reading, for a later export: not started / developing → Not yet;
approaching → Developing; proficient → Proficient; mastered → Extending. Keep the
counts behind each level (independent correct answers, distinct questions and
patterns) with any export, since that is what makes a level defensible.

## OmaLocker

A student's progress is one JSON file on their device. A Markdown summary per unit
(skills, levels, dates) written into the Locker would let the student own and carry it,
like the rest of their school life. Only with the same rules as the Locker: the
student's device, the student's file.

## AI

None, by design: the student build is AI-free until leadership approves the consent and
AI-use policy. AceAP has an AI tutor; if one is ever wanted here it needs a flag that
defaults off and an entry in `docs/decisions.md` first.
