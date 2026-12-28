// ProgressStore.qml with real files, in a Quickshell that opens no window.
// Skipped where Quickshell isn't installed.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { chmodSync, copyFileSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const skip = spawnSync("quickshell", ["--version"]).status === 0 ? (process.getuid?.() === 0 ? "root can read every file" : false) : "needs quickshell";
const repo = fileURLToPath(new URL("..", import.meta.url));
const answer = (q) => ({ q, skills: ["s"], score: 1, difficulty: 3, pattern: "", mode: "custom", try: 1, hints: 0, solution: false, at: 1, sitting: 1 });
const saved = (...qs) => ({ version: 1, evidence: qs.map(answer), lessons: {}, sittings: 1 });

// Opens the store on `state`, saves one new answer if asked, and reports.
async function open(t, prepare, { add = true } = {}) {
  const root = mkdtempSync(join(tmpdir(), "omaphysics-store-"));
  const state = join(root, "state");
  const file = join(state, "progress.json");
  t.after(() => { spawnSync("chmod", ["-R", "u+rwX", root]); rmSync(root, { recursive: true, force: true }); });
  mkdirSync(state);
  mkdirSync(join(root, "config"));
  for (const f of ["ProgressStore.qml", "Tutor.js"]) copyFileSync(join(repo, f), join(root, "config", f));
  prepare?.(file, state);
  writeFileSync(join(root, "config/shell.qml"), `
import QtQuick
import Quickshell
ShellRoot {
  ProgressStore {
    id: store
    directory: ${JSON.stringify(state)}
    onLoadedChanged: {
      ${add ? `update(Object.assign({}, progress, { evidence: progress.evidence.concat([${JSON.stringify(answer("new"))}]) }))` : ""}
    }
  }
  Timer { interval: 1800; running: true; onTriggered: { console.log("STORE " + JSON.stringify({ notice: store.notice, saving: store.saving, questions: store.progress.evidence.map(e => e.q) })); Qt.quit() } }
}`);
  const child = spawn("quickshell", ["-p", join(root, "config"), "--no-color"], { env: { ...process.env, QT_QPA_PLATFORM: "offscreen", QT_QPA_PLATFORMTHEME: "" } });
  const timer = setTimeout(() => child.kill(), 20000);
  let log = "";
  child.stdout.on("data", (d) => (log += d));
  child.stderr.on("data", (d) => (log += d));
  await new Promise((done) => child.on("close", done));
  clearTimeout(timer);
  const line = log.match(/STORE (\{.*\})/);
  assert.ok(line, log);
  return { ...JSON.parse(line[1]), file, state, others: () => readdirSync(state).filter((f) => f !== "progress.json"),
    now: () => JSON.parse(readFileSync(file, "utf8")).evidence.map((e) => e.q) };
}

test("progress store, with real files", { skip, concurrency: 4 }, async (t) => {
  const run = (name, fn) => t.test(name, fn);
  await Promise.all([
    run("no file: starts fresh and saves", async (t) => {
      const r = await open(t);
      assert.deepEqual([r.notice, r.now(), r.others()], ["", ["new"], []]);
    }),
    run("a good file: adds to it, no copy", async (t) => {
      const r = await open(t, (f) => writeFileSync(f, JSON.stringify(saved("a", "b"))));
      assert.deepEqual([r.notice, r.now(), r.others()], ["", ["a", "b", "new"], []]);
    }),
    run("damaged JSON: the original is copied, byte for byte, before saving", async (t) => {
      const text = JSON.stringify(saved("a", "b")).slice(0, -30);
      const r = await open(t, (f) => writeFileSync(f, text));
      assert.equal(r.notice, "damaged");
      assert.deepEqual(r.now(), ["new"]);
      assert.equal(r.others().length, 1);
      assert.match(r.others()[0], /^progress\.json\.damaged-\d+$/);
      assert.equal(readFileSync(join(r.state, r.others()[0]), "utf8"), text);
    }),
    run("one bad answer: the rest is kept, and so is the original", async (t) => {
      const text = JSON.stringify({ ...saved("a"), evidence: [answer("a"), { q: 7 }] });
      const r = await open(t, (f) => writeFileSync(f, text));
      assert.deepEqual([r.notice, r.now()], ["damaged", ["a", "new"]]);
      assert.equal(readFileSync(join(r.state, r.others()[0]), "utf8"), text);
    }),
    run("another version: the original is copied before saving", async (t) => {
      const text = JSON.stringify({ ...saved("a"), version: 2 });
      const r = await open(t, (f) => writeFileSync(f, text));
      assert.equal(r.notice, "version");
      assert.match(r.others()[0], /^progress\.json\.version-\d+$/);
      assert.equal(readFileSync(join(r.state, r.others()[0]), "utf8"), text);
    }),
    run("only opening it changes nothing on disk", async (t) => {
      const r = await open(t, (f) => writeFileSync(f, "not json"), { add: false });
      assert.deepEqual([r.notice, readFileSync(r.file, "utf8"), r.others()], ["damaged", "not json", []]);
    }),
    run("unreadable file: nothing is saved over it", async (t) => {
      const text = JSON.stringify(saved("a"));
      const r = await open(t, (f) => { writeFileSync(f, text); chmodSync(f, 0o000); });
      chmodSync(r.file, 0o600);
      assert.deepEqual([r.notice, r.saving, readFileSync(r.file, "utf8"), r.others()], ["blocked", "blocked", text, []]);
    }),
    run("the copy fails: nothing is saved over the original", async (t) => {
      const r = await open(t, (f, dir) => { writeFileSync(f, "not json"); chmodSync(dir, 0o500); });
      chmodSync(r.state, 0o700);
      assert.deepEqual([r.notice, readFileSync(r.file, "utf8"), r.others()], ["blocked", "not json", []]);
    }),
    run("a save fails: the student is told", async (t) => {
      const r = await open(t, (f, dir) => { writeFileSync(f, JSON.stringify(saved("a"))); chmodSync(dir, 0o500); });
      chmodSync(r.state, 0o700);
      assert.deepEqual([r.notice, r.now()], ["failed", ["a"]]);
    }),
  ]);
});
