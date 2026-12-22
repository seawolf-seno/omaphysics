// Merging practice records from two sources into suggested objective levels.
// Students and records here are made up.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { execFileSync } from "node:child_process";
import { T } from "./load-tutor.mjs";
import { mergeRecords, suggest, suggestionsCsv } from "../tools/mastery-sync.mjs";

const map = JSON.parse(readFileSync(new URL("../content/ap1-objective-map.json", import.meta.url), "utf8"));
const course = JSON.parse(readFileSync(new URL("../data/course.json", import.meta.url), "utf8"));
const DAY = 86400000;
const t0 = Date.UTC(2027, 0, 11, 16);

function record(source, student, n, skill, extra = {}) {
  return JSON.stringify({
    schema: "pacos.practice-evidence/1", source, id: `${source}-${n}`, student, course: "physics-1",
    question: `physics-1.q.${skill.split(".").pop()}-${source}-${n}`, skills: [`physics-1.${skill}`],
    pattern: `p${n % 2}`, score: 1, difficulty: 3, mode: "skill_quiz", try: 1, hints: 0, solution: false, tutor: false,
    at: new Date(t0 + n * DAY / 24).toISOString(), sitting: n < 50 ? "a" : "b", ...extra,
  });
}

// Each source alone gives two correct answers per projectile skill: not yet
// Proficient (that needs three different questions right). Together, four.
const PROJECTILE = ["scalars-vectors", "vector-components", "projectile-horizontal", "projectile-angled"];
function demo() {
  const plugin = [], aceap = [];
  PROJECTILE.forEach((s, i) => {
    plugin.push(record("omaphysics", "avery.demo", i * 2, s), record("omaphysics", "avery.demo", i * 2 + 1, s));
    aceap.push(record("aceap", "avery.demo", 50 + i * 2, s), record("aceap", "avery.demo", 51 + i * 2, s));
  });
  aceap.push(record("aceap", "avery.demo", 60, "projectile-angled", { tutor: true, score: 0 }));
  aceap.push(record("aceap", "avery.demo", 50, "scalars-vectors")); // the same answer exported twice
  aceap.push("not a record", JSON.stringify({ schema: "something-else/1" }));
  plugin.push(record("omaphysics", "jules.demo", 1, "xt-graphs", { score: 0 }));
  return { plugin: plugin.join("\n"), aceap: aceap.join("\n") };
}

test("objective map: every course skill is in exactly one objective", () => {
  const all = map.objectives.flatMap((o) => o.skills);
  assert.equal(new Set(all).size, all.length);
  assert.deepEqual([...all].sort(), Object.keys(course.skills).sort());
  for (const level of Object.values(map.levels)) assert.ok(["Beginning", "Developing", "Proficient"].includes(level));
});

test("merge: de-duplicates by source and id, skips lines that are not records", () => {
  const { plugin, aceap } = demo();
  const { records, skipped } = mergeRecords([plugin, aceap]);
  assert.equal(skipped, 2);
  assert.equal(records.length, 8 + 8 + 1 + 1);
  for (let i = 1; i < records.length; i++) assert.ok(records[i - 1].at <= records[i].at);
});

test("suggest: two sources together reach what neither reaches alone", () => {
  const { plugin, aceap } = demo();
  const opts = { now: t0 + 2 * DAY };
  const alone = suggest(mergeRecords([plugin]).records, map, opts).find((s) => s.student === "avery.demo");
  const both = suggest(mergeRecords([plugin, aceap]).records, map, opts).find((s) => s.student === "avery.demo");
  const ap102 = (s) => s.objectives.find((o) => o.id === "ap1-02");
  assert.notEqual(ap102(alone).level, "Proficient");
  assert.equal(ap102(both).level, "Proficient");
  assert.equal(ap102(both).practised, 4);
  assert.deepEqual(both.sources, ["aceap", "omaphysics"]);
});

test("suggest: answers given with an AI tutor are left out unless asked for", () => {
  const { plugin, aceap } = demo();
  const { records } = mergeRecords([plugin, aceap]);
  const off = suggest(records, map, { now: t0 + 2 * DAY }).find((s) => s.student === "avery.demo");
  const on = suggest(records, map, { now: t0 + 2 * DAY, includeTutor: true }).find((s) => s.student === "avery.demo");
  assert.equal(off.tutorLeftOut, 1);
  assert.equal(on.tutorLeftOut, 0);
  assert.equal(on.answers, off.answers + 1);
});

test("suggest: no level until half an objective's skills are practised, and none for in-person-only objectives", () => {
  const { plugin } = demo();
  const jules = suggest(mergeRecords([plugin]).records, map, { now: t0 + DAY }).find((s) => s.student === "jules.demo");
  const ap101 = jules.objectives.find((o) => o.id === "ap1-01");
  assert.equal(ap101.practised, 1);
  assert.equal(ap101.level, null);
  assert.equal(jules.objectives.find((o) => o.id === "ap1-14").level, null);
});

test("csv: mastery.csv columns, quoted evidence, says it is not an in-person check", () => {
  const { plugin, aceap } = demo();
  const results = suggest(mergeRecords([plugin, aceap]).records, map, { now: t0 + 2 * DAY });
  const csv = suggestionsCsv(results, "2027-01-13");
  const lines = csv.trim().split("\n");
  assert.equal(lines[0], "date,student,objective,level,evidence");
  assert.equal(lines.length, 2);
  assert.match(lines[1], /^2027-01-13,avery\.demo,ap1-02,Proficient,"Practice suggestion \(aceap \+ omaphysics\): 4 of 5 skills, 16 answers; .*Not an in-person check\."$/);
});

test("the plugin's own export is read by the merge tool", () => {
  const p = T.emptyProgress();
  p.evidence.push({ q: "physics-1.q.x", skills: ["physics-1.u7.spring-period"], score: 1, difficulty: 3, pattern: "", mode: "skill_quiz", try: 1, hints: 0, solution: false, at: t0, sitting: 1 });
  const { records, skipped } = mergeRecords([T.exportText(p, "avery.demo", "physics-1")]);
  assert.equal(skipped, 0);
  assert.equal(records[0].sitting, "omaphysics:omaphysics-1");
});

test("command line: writes suggestions and a report", () => {
  const dir = mkdtempSync(join(tmpdir(), "omaphysics-sync-"));
  const { plugin, aceap } = demo();
  writeFileSync(join(dir, "a.jsonl"), plugin);
  writeFileSync(join(dir, "b.jsonl"), aceap);
  const tool = new URL("../tools/mastery-sync.mjs", import.meta.url).pathname;
  const out = execFileSync("node", [tool, "--date", "2027-01-13", "--report", join(dir, "r.md"), join(dir, "a.jsonl"), join(dir, "b.jsonl")], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
  assert.match(out, /avery\.demo,ap1-02,/);
  const md = readFileSync(join(dir, "r.md"), "utf8");
  assert.match(md, /## jules\.demo/);
  assert.match(md, /Horizontally launched projectiles|Scalars and vectors|Vector components|Projectiles launched at an angle/);
  assert.match(md, /1 given with an AI tutor's help were left out/);
});
