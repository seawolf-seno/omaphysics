import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { T } from "./load-tutor.mjs";

const data = (f) => JSON.parse(readFileSync(new URL(`../data/${f}`, import.meta.url)));
const units = [1, 2, 3, 4, 5, 6, 7, 8].map((n) => data(`unit-${n}.json`));
const questions = Object.assign({}, ...units.map((u) => u.questions));
const course = data("course.json");

function keyResponse(q) {
  switch (q.type) {
    case "multiple_choice": return { choiceId: q.correct };
    case "multi_select": return { choiceIds: q.correctIds };
    case "numeric": return { value: String(q.answer) };
    case "expression": return { value: q.answer };
    case "ordering": return { order: q.correctOrder };
    case "matching": return { pairs: q.pairs };
  }
}

test("every answer key in the course grades as correct", () => {
  const failures = [];
  for (const q of Object.values(questions)) {
    const r = T.grade(q, keyResponse(q));
    if (r.status !== "graded" || !r.correct) failures.push(`${q.id}: ${JSON.stringify(r)}`);
  }
  assert.deepEqual(failures, []);
  assert.equal(Object.keys(questions).length, 1573);
});

test("every authored common error is caught and named", () => {
  const failures = [];
  for (const q of Object.values(questions)) {
    for (const e of q.commonErrors || []) {
      const value = q.type === "numeric" ? String(e.value) : e.expr;
      const r = T.grade(q, { value });
      if (r.status !== "graded" || r.correct || r.misconception !== e.misconception) failures.push(`${q.id} ${value}: ${JSON.stringify(r)}`);
    }
  }
  assert.deepEqual(failures, []);
});

test("wrong multiple-choice answers carry the distractor's rationale", () => {
  const q = questions["physics-1.q.pd-1"];
  const r = T.grade(q, { choiceId: "b" });
  assert.equal(r.correct, false);
  assert.match(r.note, /wrong sign/);
});

test("numbers can be typed the ways students type them", () => {
  for (const [typed, want] of [["12.5", 12.5], ["25/2", 12.5], ["−7", -7], ["2*sqrt(3)", 2 * Math.sqrt(3)], ["√(4)", 2], ["1,500", 1500], ["3.0e8", 3e8], ["2π", 2 * Math.PI], [" 4 ", 4]])
    assert.ok(Math.abs(T.parseNumber(typed) - want) < 1e-9, typed);
});

test("expressions accept equivalent forms and implicit multiplication", () => {
  const vt = T.compileExpression("v t", ["v", "t"]);
  const vt2 = T.compileExpression("t*v", ["v", "t"]);
  assert.ok(T.expressionsEquivalent(vt, vt2, ["v", "t"], null, "seed"));
  const a = T.compileExpression("v^2/(2g)", ["v", "g"]);
  const b = T.compileExpression("0.5*v*v/g", ["v", "g"]);
  assert.ok(T.expressionsEquivalent(a, b, ["v", "g"], [0.5, 5], "seed"));
  const th = T.compileExpression("v sin(theta)", ["v", "theta"]);
  assert.ok(Number.isFinite(th.evaluate({ v: 2, theta: 0.5 })));
  assert.ok(T.expressionsEquivalent(T.compileExpression("vsinθ", ["v", "theta"]), T.compileExpression("v*sin(theta)", ["v", "theta"]), ["v", "theta"], null, "s"));
});

test("the expression reader refuses anything but arithmetic", () => {
  for (const bad of ["alert(1)", "x=1;y", "this.constructor", "a[0]", "Math.PI", "log(x)", "2+", "(2", "x"]) {
    assert.throws(() => T.compileExpression(bad, ["v"]), (e) => typeof e.userMessage === "string", bad);
  }
  const r = T.grade({ type: "numeric", answer: 3, tolerance: { abs: 0.1 } }, { value: "three" });
  assert.equal(r.status, "invalid");
});

test("numeric tolerance is absolute or relative, and a flipped sign is named", () => {
  const q = { type: "numeric", answer: 9.8, tolerance: { rel: 0.02 }, commonErrors: [] };
  assert.equal(T.grade(q, { value: "9.9" }).correct, true);
  assert.equal(T.grade(q, { value: "10.2" }).correct, false);
  assert.match(T.grade(q, { value: "-9.8" }).note, /wrong sign/);
});

test("multi-select with a missing right option says so", () => {
  const q = { type: "multi_select", choices: [{ id: "a" }, { id: "b" }, { id: "c" }], correctIds: ["a", "b"] };
  const r = T.grade(q, { choiceIds: ["a"] });
  assert.equal(r.correct, false);
  assert.match(r.note, /missing/);
});

// ── Mastery ──
const ev = (q, score, extra = {}) => ({ q, skills: ["s"], score, difficulty: 3, pattern: q.replace(/\d+$/, ""), mode: "guided_practice", try: 1, hints: 0, solution: false, at: 0, sitting: 1, ...extra });

test("no evidence is not started; one answer is developing", () => {
  assert.equal(T.skillState([]).level, "not_started");
  assert.equal(T.skillState([ev("a1", 1)]).level, "developing");
});

test("repeating one question cannot reach proficient", () => {
  const items = Array.from({ length: 20 }, () => ev("a1", 1));
  assert.notEqual(T.skillState(items).level, "proficient");
  assert.notEqual(T.skillState(items).level, "mastered");
});

test("several different correct answers reach proficient; mastered also needs a quiz and two sittings", () => {
  const items = ["a1", "a2", "b1", "b2", "c1", "c2"].map((q) => ev(q, 1));
  assert.equal(T.skillState(items).level, "proficient");
  const more = items.concat([ev("d1", 1, { mode: "skill_quiz", sitting: 2 }), ev("d2", 1, { mode: "skill_quiz", sitting: 2 })]);
  assert.equal(T.skillState(more).level, "mastered");
});

test("assisted success counts for much less than independent success", () => {
  const free = T.skillState(["a1", "a2", "b1", "b2"].map((q) => ev(q, 1)));
  const helped = T.skillState(["a1", "a2", "b1", "b2"].map((q) => ev(q, 1, { solution: true })));
  assert.ok(free.estimate > helped.estimate);
  assert.equal(helped.independentCorrect, 0);
});

test("review is flagged when a proficient skill starts missing, and when it is due", () => {
  const base = ["a1", "a2", "b1", "b2", "c1", "c2"].map((q, i) => ev(q, 1, { at: i }));
  const state = T.skillState(base);
  assert.equal(T.needsReview(base, state, 10), "");
  assert.equal(T.needsReview(base, state, 4 * 86400000), "due");
  const missed = base.concat([ev("e1", 0, { at: 7 }), ev("e2", 0, { at: 8 })]);
  assert.notEqual(T.needsReview(missed, T.skillState(missed), 9), "");
});

// ── Practice and next step ──
test("a practice draw serves unseen questions first and varies patterns", () => {
  const set = units[0].sets["physics-1.ex.u1.motion-graphs"] || Object.values(units[0].sets).find((s) => s.kind === "exercise");
  const picked = T.drawQuestions(set, units[0].questions, [], "seed");
  assert.equal(picked.length, set.perAttempt);
  assert.equal(new Set(picked).size, picked.length);
  const seen = picked.map((q) => ev(q, 1, { skills: units[0].questions[q].skills }));
  const again = T.drawQuestions(set, units[0].questions, seen, "seed2");
  const fresh = again.filter((q) => !picked.includes(q));
  assert.ok(fresh.length >= Math.min(set.perAttempt, set.questions.length - set.perAttempt));
});

test("next step starts with the first lesson, then practice once lessons are read", () => {
  const p = T.emptyProgress();
  const first = T.nextStep(course, p, {});
  assert.equal(first.kind, "lesson");
  assert.equal(first.lesson.id, course.units[0].topics[0].lessons[0].id);
  for (const l of course.units[0].topics[0].lessons) p.lessons[l.id] = 1;
  assert.equal(T.nextStep(course, p, {}).kind, "practice");
});

test("saved progress is read defensively", () => {
  assert.deepEqual(T.parseProgress("not json"), T.emptyProgress());
  assert.deepEqual(T.parseProgress(JSON.stringify({ version: 99 })), T.emptyProgress());
  const p = T.parseProgress(JSON.stringify({ version: 1, lessons: { "ok.id": 5, "<img>": 1 }, evidence: [{ q: "a", skills: ["s", "<b>"], score: 7, mode: "eval" }, { q: "<script>" }] }));
  assert.deepEqual(Object.keys(p.lessons), ["ok.id"]);
  assert.equal(p.evidence.length, 1);
  assert.equal(p.evidence[0].score, 1);
  assert.equal(p.evidence[0].mode, "custom");
  assert.deepEqual(p.evidence[0].skills, ["s"]);
});

test("reading progress says when the file held more than could be used", () => {
  const status = (v) => T.readProgress(typeof v === "string" ? v : JSON.stringify(v)).status;
  const good = { version: 1, evidence: [{ q: "a", skills: ["s"], score: 1 }], lessons: { "l.a": 5 }, sittings: 1 };
  assert.equal(status(good), "ok");
  assert.equal(status(T.emptyProgress()), "ok");
  for (const v of ["", "not json", JSON.stringify(good).slice(0, -20), "null", "[]", {}]) assert.equal(status(v), "damaged", JSON.stringify(v));
  assert.equal(status({ ...good, version: 2 }), "version");
  assert.equal(status({ ...good, evidence: {} }), "damaged");
  assert.equal(status({ ...good, lessons: null }), "damaged");
  assert.equal(status({ ...good, lessons: { "l.a": "x" } }), "damaged");
  const partly = T.readProgress(JSON.stringify({ ...good, evidence: [good.evidence[0], { q: 7 }] }));
  assert.equal(partly.status, "damaged");
  assert.equal(partly.progress.evidence.length, 1);
  // What we save ourselves always reads back whole, even past the cap.
  const many = { ...good, evidence: Array(T.MAX_EVIDENCE + 5).fill(good.evidence[0]) };
  assert.equal(status(many), "ok");
});

test("practice record: one line per answer, no question text, student label cleaned", () => {
  const p = T.emptyProgress();
  p.evidence.push(
    { q: "physics-1.q.a", skills: ["physics-1.xt-graphs"], score: 1, difficulty: 2, pattern: "read-slope", mode: "guided_practice", try: 1, hints: 0, solution: false, at: Date.UTC(2027, 0, 5, 15), sitting: 3 },
    { q: "physics-1.q.b", skills: ["physics-1.vt-graphs", "physics-1.xt-graphs"], score: 0.5, difficulty: 3, pattern: "area", mode: "skill_quiz", try: 2, hints: 1, solution: true, at: Date.UTC(2027, 0, 6, 15), sitting: 4 },
  );
  const text = T.exportText(p, "river.t<b>", "physics-1");
  const lines = text.trim().split("\n").map((l) => JSON.parse(l));
  assert.equal(lines.length, 2);
  assert.equal(lines[0].schema, "pacos.practice-evidence/1");
  assert.equal(lines[0].student, "river.tb");
  assert.equal(lines[0].at, "2027-01-05T15:00:00.000Z");
  assert.equal(lines[1].sitting, "omaphysics-4");
  assert.equal(lines[1].tutor, false);
  assert.notEqual(lines[0].id, lines[1].id);
  assert.deepEqual(Object.keys(lines[1]).sort(), ["at", "course", "difficulty", "hints", "id", "mode", "pattern", "question", "schema", "score", "sitting", "skills", "solution", "source", "student", "try", "tutor"]);
});
