// What students are told about checked answers must be true of the question they see.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { T } from "./load-tutor.mjs";
import { questionPrint } from "../tools/question-print.mjs";

const read = (path) => JSON.parse(readFileSync(new URL(path, import.meta.url), "utf8"));
const strings = read("../i18n/en.json");
const { checks } = read("../data/checks.json");
String.prototype.arg ||= function (v) { return this.replace("%1", v); }; // Qt's, for Node

test("every check is for the question as it reads now", () => {
  const questions = {};
  for (let n = 1; n <= 8; n++) Object.assign(questions, read(`../data/unit-${n}.json`).questions);
  assert.ok(Object.keys(checks).length > 0);
  for (const [id, c] of Object.entries(checks)) {
    assert.ok(questions[id], id);
    assert.equal(c.q, questionPrint(questions[id]), `${id} changed since it was checked: run tools/import-checks.mjs`);
    assert.ok(["proved", "confirmed", "reviewed"].includes(c.state));
    if (c.state !== "proved") assert.ok(c.teachers >= 2);
  }
});
test("the note claims no more than was done", () => {
  const Tutor = T, t = (k) => strings[k];
  assert.equal(Tutor.checkNote(undefined, t), "");
  assert.equal(Tutor.checkNote({ state: "disputed" }, t), "");
  assert.match(Tutor.checkNote({ state: "proved", teachers: 1 }, t), /still need to confirm/);
  assert.match(Tutor.checkNote({ state: "confirmed", teachers: 3 }, t), /3 physics teachers agree/);
  assert.doesNotMatch(Tutor.checkNote({ state: "reviewed", teachers: 2 }, t), /Lean|proved/);
});
