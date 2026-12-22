# Mastery sync: practice from Omaphysics and AceAP, levels from the teacher

Students practise AP Physics 1 in two places: Omaphysics on StudentOS, and AceAP in a
browser. Both use the same 103 skills and the same mastery engine, so their answers can
be merged and counted as if they came from one place. What comes out is a **suggested**
level per objective for the teacher to review. It is never a level on its own. An
objective's level comes from an in-person, AI-off check, as the AP Physics 1 plan says,
and the teacher decides.

Status (2026-12-21): the record format, the Omaphysics export and the merge tool work
and are tested on made-up records. The objective map is a draft for review. AceAP can't
export records yet; that is a later pull request to AceAP. Sending records into Salty
waits until Salty is hosted for real data.

## How it works today

1. **The student saves their practice record.** In Omaphysics: Mastery map (`m`), then
   "Save my practice record for my teacher". It writes
   `~/Documents/omaphysics/practice-<account>-<date>.jsonl`, and the student hands it in
   where the teacher asks (for example, a Canvas assignment). AceAP will offer the same
   download once its export is merged.
2. **The teacher merges the files.**

   ```bash
   node tools/mastery-sync.mjs --report report.md --out suggestions.csv \
     practice-*.jsonl aceap-*.jsonl
   ```

   Answers are merged per student, de-duplicated (the same file handed in twice counts
   once), put in time order and run through the shared engine (`Tutor.js`, a port of
   AceAP's). The tool never writes to `mastery.csv`.
3. **The teacher reviews.** `suggestions.csv` has OmaMastery's `mastery.csv` columns
   (`date,student,objective,level,evidence`), so rows the teacher agrees with can be
   copied into the class's `mastery.csv` after the in-person check. `report.md` shows
   every student and objective, including the ones with not enough practice yet. This is
   the same way PacTerminus exam results reach OmaMastery: as suggestions to review.

The student column is the account name the student exported under. Change it to the
name used in the class's `mastery.csv` before copying rows across.

## The record: `pacos.practice-evidence/1`

One JSON object per line, one line per graded answer:

| Field | Meaning |
|---|---|
| `schema` | `"pacos.practice-evidence/1"` |
| `source` | `"omaphysics"` or `"aceap"` |
| `id` | Unique within the source and student. Omaphysics: time, question, try. AceAP: the response id |
| `student` | Account name, letters, digits and `._@-` only |
| `course` | `"physics-1"` |
| `question` | Question id, shared by both apps (built from the same content) |
| `skills` | The skill ids the question shows (up to 8) |
| `pattern` | The problem pattern, for the variety rule |
| `score` | 0 to 1 |
| `difficulty` | 1 to 5 |
| `mode` | `lesson_check`, `guided_practice`, `skill_quiz`, `lesson_quiz`, `unit_test`, `course_review`, `exam_practice` or `custom` |
| `try` | 1 for a first try |
| `hints` | Hints shown before answering |
| `solution` | Whether the worked solution was opened |
| `tutor` | Whether an AI tutor helped with this question (AceAP only; always false in Omaphysics) |
| `at` | When, ISO 8601 |
| `sitting` | A sitting id. The engine counts sittings for the spacing rule |

A record holds **no question text and nothing the student typed**, only which question
they answered, how it went and how much help they used. Records stay on school devices
and are never committed to a repo. Test records are made up (`test/sync.test.mjs`).

AceAP stores one `mastery_evidence` row per response and skill. Its export should group
those rows by `responseId` into one record with all the skills, with `id` = the response
id, `sitting` = the attempt id and `tutor` = `tutorUsed`.

## How a suggestion is made

- **Skills to objectives**: `content/ap1-objective-map.json` is a draft for review. Each
  of the 103 skills is in exactly one of the 14 spring objectives. AP1-14 (a physics
  argument) has no skills: it is only checked in person. AP1-13 (a model from data)
  counts the data and linearizing skills, but its check is still a real measurement.
- **Enough practice**: at least half of an objective's skills need answers
  (`min_share_practised`). Otherwise the report says "not enough yet" and there is no row.
- **Level**: the weakest practised skill's engine level, in OmaMastery's words:

  | Engine | Suggested |
  |---|---|
  | Developing | Beginning |
  | Approaching | Developing |
  | Proficient | Proficient |
  | Mastered | Proficient |

  A suggestion is never Extending: that is shown in person. The mapping is in the map file
  so it can be changed.
- **AI**: answers given with an AI tutor's help are left out unless `--include-tutor` is
  given, and the report says how many were left out. Students have no AI tools until
  leadership approves a consent and AI-use policy, and the plan's checks are AI-off.
- **Review**: the evidence note counts skills due for spaced review, as the plugin shows.

## What other repos need (not done here)

Each of these belongs in its own repo. They are written down here because of the
one-repo rule.

- **AceAP** (a later pull request to levihgibbons/aceAP): a student download of their
  records in this format, next to the existing vault export, grouped as described above.
  A teacher download for a class would come later and needs AceAP hosted where real
  student data is allowed. Today's public demo is not.
- **Salty**: a `practice_evidence` table for these records: student, source, source id
  (unique with source), question, skills, score, difficulty, mode, try, hints, solution,
  `ai_condition` (`ai_on` when `tutor` is true), sitting, occurred at. Plus a table
  mapping skills to objectives, filled from the map file. Salty's `practice_attempt`
  doesn't fit: it points at Salty's own practice items. Suggestions are computed from
  these tables and shown to staff. They never go into `mastery_check`, whose trigger
  already requires a staff member to issue every level.
- **pacifica-tools**: an import tool that takes a practice file and writes it to
  `practice_evidence` (checked as `parseRecord` checks it), and a read tool that returns
  one student's suggestions to staff. This is the only door, as for every other record.
- **OmaMastery**: a "Review practice suggestions" view that reads `suggestions.csv` (or,
  later, Salty) beside a student's levels, with one key to accept a row into
  `mastery.csv` after the in-person check.
- **OmaLocker**: optionally, students' exported files could land in
  `~/Locker/Practice/` so handing in is a sync rather than an upload.

## Open decisions

- Which AceAP students use: Levi's demo, a school-hosted copy, or none. That is a decision
  for Levi and leadership. The format works with any of them.
- The objective map and the level mapping: seno's review.
- Whether practice from the fall 2026 review objectives should be mapped too.
