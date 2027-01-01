// Bring in which answers have been checked: ../omaphysics-proofs/results.json -> data/checks.json.
//   node tools/import-checks.mjs [path to omaphysics-proofs]
// A check only counts for the exact question it was made for, so run this again after
// rebuilding data/.
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { questionPrint } from "./question-print.mjs";

const here = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const from = resolve(process.argv[2] || join(here, "../omaphysics-proofs"));
const results = JSON.parse(readFileSync(join(from, "results.json"), "utf8"));
if (results.schema !== "omaphysics.checks/1") throw new Error("not an omaphysics-proofs results file");

const questions = {};
for (let n = 1; n <= 8; n++) Object.assign(questions, JSON.parse(readFileSync(join(here, `data/unit-${n}.json`), "utf8")).questions);
const checks = {};
let changed = 0;
for (const [id, c] of Object.entries(results.checks)) {
  if (!questions[id] || questionPrint(questions[id]) !== c.q) { changed++; continue; }
  if (!["proved", "confirmed", "reviewed"].includes(c.state)) throw new Error(`unknown state ${c.state}`);
  checks[id] = { q: c.q, state: c.state, teachers: Number(c.teachers) || 0 };
}
if (changed && !Object.keys(checks).length) throw new Error("no check matches this data: have the fingerprint rules drifted apart?");
writeFileSync(join(here, "data/checks.json"), JSON.stringify({ schema: results.schema, checks }, null, 1) + "\n");
console.log(`${Object.keys(checks).length} checked answers imported${changed ? `, ${changed} left out because the question has changed` : ""}`);
