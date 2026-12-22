#!/usr/bin/env node
// Merge practice records from Omaphysics and AceAP and suggest a level for
// each AP Physics 1 objective, for the teacher to review.
//
//   node tools/mastery-sync.mjs [options] FILE.jsonl ...
//
//   --map FILE        skill → objective map (default content/ap1-objective-map.json)
//   --date YYYY-MM-DD date for the suggestion rows (default today)
//   --out FILE        write suggestions there (default: print them)
//   --report FILE     also write a readable report (Markdown)
//   --include-tutor   count answers given with an AI tutor's help (left out by default)
//
// The rows use OmaMastery's mastery.csv columns (date,student,objective,level,evidence)
// so the teacher can copy the ones they agree with into the class's mastery.csv.
// This tool never writes to mastery.csv. See docs/mastery-sync.md.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { T } from "./load-tutor.mjs";

const ID = /^[A-Za-z0-9._:@-]{1,160}$/;
const SKILL = /^[a-z0-9.-]{1,120}$/;
const SOURCES = new Set(["omaphysics", "aceap"]);

/** One line of a practice file, checked; null if it isn't a usable record. */
export function parseRecord(line) {
  let r;
  try { r = JSON.parse(line); } catch { return null; }
  if (!r || typeof r !== "object" || r.schema !== T.EVIDENCE_SCHEMA) return null;
  if (!SOURCES.has(r.source) || !ID.test(String(r.id)) || !ID.test(String(r.student)) || !SKILL.test(String(r.question))) return null;
  if (!Array.isArray(r.skills)) return null;
  const skills = r.skills.filter((s) => typeof s === "string" && SKILL.test(s)).slice(0, 8);
  const at = Date.parse(r.at);
  if (!skills.length || !Number.isFinite(at)) return null;
  const int = (v, lo, hi, d) => Math.max(lo, Math.min(hi, Math.floor(Number(v)) || d));
  return {
    source: r.source, id: String(r.id), student: String(r.student), course: String(r.course ?? ""),
    q: r.question, skills,
    score: Math.max(0, Math.min(1, Number(r.score) || 0)),
    difficulty: int(r.difficulty, 1, 5, 3),
    pattern: typeof r.pattern === "string" ? r.pattern.slice(0, 80) : "",
    mode: Object.hasOwn(T.POLICY.modeWeights, r.mode) ? r.mode : "custom",
    try: int(r.try, 1, 9, 1), hints: int(r.hints, 0, 9, 0),
    solution: r.solution === true, tutor: r.tutor === true,
    at, sitting: `${r.source}:${String(r.sitting ?? "").slice(0, 80)}`,
  };
}

/** Records from several files: checked, de-duplicated by source and id, oldest first. */
export function mergeRecords(texts) {
  const seen = new Map();
  let skipped = 0;
  for (const text of texts) {
    for (const line of text.split("\n")) {
      if (!line.trim()) continue;
      const r = parseRecord(line);
      if (!r) { skipped++; continue; }
      seen.set(`${r.source}|${r.student}|${r.id}`, r);
    }
  }
  const records = [...seen.values()].sort((a, b) => a.at - b.at);
  return { records, skipped };
}

/** Suggested level per student and objective, with the reasons behind it. */
export function suggest(records, map, { includeTutor = false, now = Date.now() } = {}) {
  const byStudent = new Map();
  for (const r of records) {
    if (map.course && r.course && r.course !== map.course) continue;
    if (!byStudent.has(r.student)) byStudent.set(r.student, []);
    byStudent.get(r.student).push(r);
  }
  const out = [];
  for (const [student, all] of [...byStudent].sort(([a], [b]) => a.localeCompare(b))) {
    const used = includeTutor ? all : all.filter((r) => !r.tutor);
    const mastery = T.masteryBySkill(used, now);
    const sources = [...new Set(used.map((r) => r.source))].sort();
    const objectives = map.objectives.map((o) => {
      const practised = o.skills.filter((s) => mastery[s] && mastery[s].evidenceCount > 0);
      const answers = used.filter((r) => r.skills.some((s) => o.skills.includes(s))).length;
      let weakest = null;
      for (const s of practised) if (!weakest || T.levelRank(mastery[s].level) < T.levelRank(mastery[weakest].level)) weakest = s;
      const enough = o.skills.length > 0 && practised.length >= Math.ceil(o.skills.length * map.min_share_practised);
      const engineLevel = enough ? mastery[weakest].level : null;
      return {
        id: o.id, title: o.title, total: o.skills.length, practised: practised.length, answers,
        weakest, weakestLevel: weakest ? mastery[weakest].level : null,
        review: practised.filter((s) => mastery[s].review !== "").length,
        level: engineLevel ? map.levels[engineLevel] : null, engineLevel,
      };
    });
    out.push({ student, answers: used.length, tutorLeftOut: all.length - used.length, sources, objectives });
  }
  return out;
}

const csvCell = (v) => (/[",\n]/.test(v) ? `"${v.replace(/"/g, '""')}"` : v);

export function suggestionsCsv(results, date, skillName = (s) => s) {
  const rows = ["date,student,objective,level,evidence"];
  for (const s of results) {
    for (const o of s.objectives) {
      if (!o.level) continue;
      const note = `Practice suggestion (${s.sources.join(" + ")}): ${o.practised} of ${o.total} skills, ${o.answers} answers; ` +
        `weakest ${skillName(o.weakest)} (${o.weakestLevel})` + (o.review ? `; ${o.review} due for review` : "") + ". Not an in-person check.";
      rows.push([date, s.student, o.id, o.level, note].map(csvCell).join(","));
    }
  }
  return rows.join("\n") + "\n";
}

export function report(results, date, skillName = (s) => s) {
  const lines = [`# Practice suggestions, ${date}`, "",
    "Suggested levels from tutored practice in Omaphysics and AceAP. They are not levels: an",
    "objective's level comes from an in-person, AI-off check. Use these to see who looks ready",
    "for a check and who needs help first. A suggestion needs at least half of an objective's",
    "skills practised and follows the weakest of them.", ""];
  for (const s of results) {
    lines.push(`## ${s.student}`, "", `${s.answers} answers from ${s.sources.join(" and ") || "no source"}` +
      (s.tutorLeftOut ? `; ${s.tutorLeftOut} given with an AI tutor's help were left out` : "") + ".", "",
      "| Objective | Suggested | Skills practised | Answers | Weakest skill | Due for review |", "|---|---|---|---|---|---|");
    for (const o of s.objectives) {
      lines.push(`| ${o.id.toUpperCase()} ${o.title} | ${o.level ?? (o.total ? "not enough yet" : "in person only")} | ${o.practised} of ${o.total} | ${o.answers} | ${o.weakest ? `${skillName(o.weakest)} (${o.weakestLevel})` : ""} | ${o.review || ""} |`);
    }
    lines.push("");
  }
  return lines.join("\n");
}

function main(argv) {
  const today = new Date();
  const local = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, "0")}-${String(today.getDate()).padStart(2, "0")}`;
  const opts = { map: fileURLToPath(new URL("../content/ap1-objective-map.json", import.meta.url)), date: local, files: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--map" || a === "--date" || a === "--out" || a === "--report") opts[a.slice(2)] = argv[++i];
    else if (a === "--include-tutor") opts.includeTutor = true;
    else if (a === "-h" || a === "--help") { console.log(readFileSync(fileURLToPath(import.meta.url), "utf8").split("\n").slice(1, 15).map((l) => l.replace(/^\/\/ ?/, "")).join("\n")); return 0; }
    else opts.files.push(a);
  }
  if (!opts.files.length) { console.error("mastery-sync: give one or more practice files (.jsonl). --help for options."); return 2; }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(opts.date)) { console.error("mastery-sync: --date must be YYYY-MM-DD"); return 2; }
  const map = JSON.parse(readFileSync(opts.map, "utf8"));
  const course = JSON.parse(readFileSync(fileURLToPath(new URL("../data/course.json", import.meta.url)), "utf8"));
  const skillName = (s) => course.skills[s]?.name ?? s;
  const { records, skipped } = mergeRecords(opts.files.map((f) => readFileSync(f, "utf8")));
  const results = suggest(records, map, { includeTutor: opts.includeTutor });
  const csv = suggestionsCsv(results, opts.date, skillName);
  if (opts.out) writeFileSync(opts.out, csv); else process.stdout.write(csv);
  if (opts.report) writeFileSync(opts.report, report(results, opts.date, skillName) + "\n");
  const n = csv.trim().split("\n").length - 1;
  const count = (k, one, many) => `${k} ${k === 1 ? one : many}`;
  console.error(`mastery-sync: ${count(records.length, "answer", "answers")} from ${count(results.length, "student", "students")}; ${count(n, "suggestion", "suggestions")}` + (skipped ? `; ${skipped} lines skipped (not practice records)` : "") + ".");
  return 0;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) process.exitCode = main(process.argv.slice(2));
