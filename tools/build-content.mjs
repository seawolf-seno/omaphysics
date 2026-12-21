// Export AceAP's AP Physics 1 course (levihgibbons/aceAP, content/courses/physics-1)
// into the JSON the plugin reads: data/course.json (the map of the course) and
// data/unit-N.json (lessons, questions, practice sets, misconceptions).
//
//   node --import ./tools/register.mjs tools/build-content.mjs <path to an aceAP checkout>
//
// Text is rendered to Qt RichText here, once, by tools/render.mjs, so the
// shell never parses Markdown or LaTeX. The build fails on a broken reference
// or on any tag outside render.mjs's list.
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { ALLOWED_TAGS, inline, latexToHtml, markdownToHtml, tagsIn } from "./render.mjs";

const repo = resolve(process.argv[2] || "");
const courseDir = join(repo, "content/courses/physics-1");
const outDir = join(dirname(fileURLToPath(import.meta.url)), "..", "data");
mkdirSync(outDir, { recursive: true });

let commit = "unknown";
try { commit = execFileSync("git", ["-C", repo, "rev-parse", "--short", "HEAD"], { encoding: "utf8" }).trim(); } catch {}

const parts = [];
for (let n = 1; n <= 8; n++) parts.push((await import(join(courseDir, `unit-${n}.ts`)))[`unit${n}`]);

const problems = [];
const md = (s) => (s ? markdownToHtml(s) : "");
const il = (s) => (s ? inline(s) : "");

// Omaphysics' own simulations (content/sims.json), placed after a block of
// an AceAP lesson. Each placement must find exactly one block.
const here = dirname(fileURLToPath(import.meta.url));
const simSpec = JSON.parse(readFileSync(join(here, "..", "content", "sims.json"), "utf8"));
const SIMS = new Set(["motion-lab", "projectile", "energy-bars", "mass-spring", "push", "collision", "rotors", "ramp-race", "buoyancy"]);
const SHAPES = new Set(JSON.parse(readFileSync(join(here, "..", "Plot.js"), "utf8").match(/var SHAPES = (\[[^\]]*\])/)[1]));
const placed = new Set();
const plainText = (b) => JSON.stringify(b).replace(/<[^>]+>/g, "").replace(/&amp;/g, "&");

function simBlock(spec, where) {
  if (!SIMS.has(spec.sim)) problems.push(`${where}: unknown sim ${spec.sim}`);
  const out = { t: "sim", sim: spec.sim, params: spec.params || {}, title: spec.title || "", lead: il(spec.lead), explore: (spec.explore || []).map(il) };
  if (/[<>]/.test(out.title)) problems.push(`${where}: the title is shown as plain text; no markup`);
  const p = spec.predict;
  if (p) {
    if (!Array.isArray(p.choices) || p.choices.length < 2 || p.choices.length > 4) problems.push(`${where}: a prediction needs 2 to 4 choices`);
    if (!Number.isInteger(p.answer) || p.answer < 0 || p.answer >= (p.choices || []).length) problems.push(`${where}: answer ${p.answer} is not a choice`);
    for (const c of p.choices || []) if (c.shape && !SHAPES.has(c.shape)) problems.push(`${where}: unknown shape ${c.shape}`);
    if (!p.question || !p.reveal) problems.push(`${where}: a prediction needs a question and a reveal`);
    out.predict = { question: il(p.question), choices: (p.choices || []).map((c) => ({ label: il(c.label), shape: c.shape || "" })), answer: p.answer, reveal: il(p.reveal) };
  }
  return out;
}

function placeSims(lessonId, blocks) {
  simSpec.placements.forEach((spec, i) => {
    if (spec.lesson !== lessonId) return;
    const where = `content/sims.json placement ${i} (${lessonId})`;
    const hits = blocks.map((b, j) => (plainText(b).includes(spec.after) ? j : -1)).filter((j) => j >= 0);
    if (hits.length !== 1) { problems.push(`${where}: "${spec.after}" matches ${hits.length} blocks, not 1`); return; }
    blocks.splice(hits[0] + 1, 0, simBlock(spec, where));
    placed.add(i);
  });
}

function checkHtml(where, html) {
  for (const t of tagsIn(html)) {
    if (!ALLOWED_TAGS.has(t.name)) problems.push(`${where}: tag <${t.name}> is not allowed`);
    else if (t.attrs && !(t.name === "table" && /^border="0" cellpadding="4"$/.test(t.attrs)) && !(t.name === "p" && t.attrs === 'align="center"'))
      problems.push(`${where}: attributes on <${t.name}> are not allowed`);
  }
  return html;
}

function question(q) {
  const b = q.body;
  const out = {
    id: q.id,
    skills: q.skillIds,
    difficulty: q.difficulty,
    pattern: q.pattern,
    type: b.type,
    prompt: md(q.prompt),
    hints: (q.hints || []).map(md),
    solution: md(q.solution),
  };
  if (q.stimulus) out.stimulus = q.stimulus.simulation;
  const choice = (c) => ({ id: c.id, html: il(c.text), rationale: il(c.rationale), misconception: c.misconception || "" });
  switch (b.type) {
    case "multiple_choice": out.choices = b.choices.map(choice); out.correct = b.correctChoiceId; break;
    case "multi_select": out.choices = b.choices.map(choice); out.correctIds = b.correctChoiceIds; break;
    case "numeric":
      out.answer = b.answer;
      out.tolerance = { abs: b.tolerance.abs ?? 0, rel: b.tolerance.rel ?? 0 };
      out.unit = b.unit ? il(b.unit) : "";
      out.commonErrors = (b.commonErrors || []).map((e) => ({ value: e.value, misconception: e.misconception, note: il(e.note) }));
      break;
    case "expression":
      out.answer = b.answer;
      out.variables = b.variables;
      if (b.domain) out.domain = b.domain;
      out.commonErrors = (b.commonErrors || []).map((e) => ({ expr: e.expr, misconception: e.misconception, note: il(e.note) }));
      out.inputHint = b.inputHint || "";
      break;
    case "ordering": out.items = b.items.map((it) => ({ id: it.id, html: il(it.text) })); out.correctOrder = b.correctOrder; break;
    case "matching":
      out.left = b.left.map((it) => ({ id: it.id, html: il(it.text) }));
      out.right = b.right.map((it) => ({ id: it.id, html: il(it.text) }));
      out.pairs = b.pairs;
      break;
    default: problems.push(`${q.id}: question type ${b.type} is not supported`);
  }
  return out;
}

function block(b, where) {
  switch (b.type) {
    case "text": return { t: "text", html: md(b.md) };
    case "callout": return { t: "callout", tone: b.tone, title: b.title || "", html: md(b.md) };
    case "definition": return { t: "definition", term: il(b.term), html: md(b.md) };
    case "formula": return { t: "formula", html: latexToHtml(b.latex, true), caption: il(b.caption) };
    case "worked_example":
      return { t: "example", title: il(b.title), problem: md(b.problem), steps: b.steps.map((s) => ({ title: il(s.title), html: md(s.md) })), answer: md(b.answer) };
    case "check": return { t: "check", q: b.questionId, lead: il(b.lead) };
    case "simulation": return { t: "sim", sim: b.simId, params: b.params || {}, title: il(b.title), explore: (b.explore || []).map(il) };
    case "note_prompt": return { t: "note", title: il(b.suggestedTitle), html: md(b.prompt) };
    case "tutor_prompt": return { t: "think", prompts: b.prompts.map(il) };
    case "summary": return { t: "summary", points: b.points.map(il) };
    default: problems.push(`${where}: block type ${b.type} is not supported`); return null;
  }
}

const course = {
  id: "physics-1",
  title: "AP Physics 1",
  source: { repo: "https://github.com/levihgibbons/aceAP", commit, path: "content/courses/physics-1" },
  units: [],
  skills: {},
  formulas: [],
  counts: { lessons: 0, questions: 0, practiceSets: 0 },
};

const allQuestionIds = new Set(parts.flatMap((p) => p.questions.map((q) => q.id)));

parts.forEach((part, idx) => {
  const n = idx + 1;
  const unit = part.units[0];
  const file = { unit: n, lessons: {}, questions: {}, sets: {}, misconceptions: {} };

  for (const q of part.questions) file.questions[q.id] = question(q);
  for (const m of part.misconceptions)
    file.misconceptions[m.id] = { title: il(m.title), skill: m.skillId, html: md(m.description), remediation: md(m.remediation) };
  for (const s of part.skills) course.skills[s.id] = { name: s.name, description: s.description, unit: n, prerequisites: s.prerequisites || [] };

  const sets = part.assessments;
  for (const a of sets) {
    for (const qid of a.questionIds) if (!file.questions[qid]) problems.push(`${a.id}: question ${qid} is not in unit ${n}`);
    file.sets[a.id] = {
      kind: a.kind, title: a.title, description: a.description || "", questions: a.questionIds,
      perAttempt: a.config?.questionsPerAttempt || a.questionIds.length,
      feedback: a.config?.feedback || "after_submit",
      hints: (a.config?.assistance || "disabled") === "allowed",
    };
  }

  const unitOut = {
    n, id: unit.id, title: unit.title, description: unit.description || "", topics: [],
    tests: sets.filter((a) => !a.topicId && a.kind !== "exercise").map((a) => ({ id: a.id, kind: a.kind, title: a.title, count: a.config?.questionsPerAttempt || a.questionIds.length })),
  };
  for (const t of unit.topics) {
    const topicSets = sets.filter((a) => a.topicId === t.id);
    unitOut.topics.push({
      id: t.id, title: t.title, description: t.description,
      lessons: t.lessons.map((l) => ({ id: l.id, title: l.title, summary: l.summary, minutes: l.estMinutes, skills: l.skillIds })),
      sets: topicSets.map((a) => ({ id: a.id, kind: a.kind, title: a.title, count: a.config?.questionsPerAttempt || a.questionIds.length })),
    });
    for (const l of t.lessons) {
      const blocks = l.blocks.map((b, i) => block(b, `${l.id}#${i}`)).filter(Boolean);
      placeSims(l.id, blocks);
      for (const b of blocks) {
        if (b.t === "check" && !allQuestionIds.has(b.q)) problems.push(`${l.id}: check ${b.q} does not exist`);
        if (b.t === "check" && !file.questions[b.q]) problems.push(`${l.id}: check ${b.q} lives in another unit`);
        if (b.t === "formula") course.formulas.push({ unit: n, lesson: l.id, lessonTitle: l.title, html: b.html, caption: b.caption });
      }
      file.lessons[l.id] = { title: l.title, summary: l.summary, minutes: l.estMinutes, skills: l.skillIds, topic: t.id, blocks };
      course.counts.lessons++;
    }
  }
  course.units.push(unitOut);
  course.counts.questions += part.questions.length;
  course.counts.practiceSets += sets.length;

  const json = JSON.stringify(file);
  const walk = (v, where) => {
    if (typeof v === "string") { if (v.includes("<")) checkHtml(where, v); }
    else if (Array.isArray(v)) v.forEach((x, i) => walk(x, `${where}[${i}]`));
    else if (v && typeof v === "object") for (const [k, x] of Object.entries(v)) walk(x, `${where}.${k}`);
  };
  walk(file, `unit-${n}`);
  writeFileSync(join(outDir, `unit-${n}.json`), json + "\n");
});

course.formulas.forEach((f, i) => checkHtml(`formula ${i}`, f.html));
simSpec.placements.forEach((spec, i) => { if (!placed.has(i)) problems.push(`content/sims.json placement ${i}: lesson ${spec.lesson} not found`); });
writeFileSync(join(outDir, "course.json"), JSON.stringify(course, null, 1) + "\n");

if (problems.length) {
  console.error(problems.slice(0, 40).join("\n"));
  console.error(`${problems.length} problem(s); fix them before committing data/.`);
  process.exit(1);
}
console.log(`physics-1 @ ${commit}: ${course.units.length} units, ${course.counts.lessons} lessons, ${course.counts.questions} questions, ${course.counts.practiceSets} practice sets, ${course.formulas.length} formulas, ${placed.size} simulations placed`);
