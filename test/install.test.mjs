// install.sh against a scratch home, with stand-ins for the omarchy commands.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("../install.sh", import.meta.url));
const ID = "seawolf.omaphysics";

function home(t) {
  const root = mkdtempSync(join(tmpdir(), "omaphysics-install-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const bin = join(root, "bin");
  const plugins = join(root, "config/omarchy/plugins");
  mkdirSync(bin);
  mkdirSync(plugins, { recursive: true });
  const tool = (name, body) => writeFileSync(join(bin, name), `#!/bin/bash\n${body}\n`, { mode: 0o755 });
  tool("omarchy", `echo "$*" >> "${root}/calls"; [[ $1 == plugin ]] && exit \${VALIDATE_EXIT:-0}; exit 0`);
  tool("omarchy-shell", "exit 0");
  const dest = join(plugins, ID);
  const env = { ...process.env, HOME: root, XDG_CONFIG_HOME: join(root, "config"), PATH: `${bin}:${process.env.PATH}` };
  return {
    root, plugins, dest, tool, env,
    old() {
      mkdirSync(dest);
      writeFileSync(join(dest, "manifest.json"), JSON.stringify({ id: ID, version: "0.0.1" }));
      writeFileSync(join(dest, "Gone.qml"), "old");
    },
    run: (extra = {}, ...args) => spawnSync("bash", [script, ...args], {
      encoding: "utf8", timeout: 8000, killSignal: "SIGKILL", env: { ...env, ...extra },
    }),
    calls: () => (existsSync(join(root, "calls")) ? readFileSync(join(root, "calls"), "utf8") : ""),
  };
}
const until = async (check) => { for (let i = 0; i < 200 && !check(); i++) await new Promise((r) => setTimeout(r, 25)); assert.ok(check()); };
const version = (dest) => JSON.parse(readFileSync(join(dest, "manifest.json"))).version;

test("install: a first install copies only the runtime files", (t) => {
  const h = home(t);
  const r = h.run();
  assert.equal(r.status, 0, r.stderr);
  for (const f of ["Panel.qml", "ProgressStore.qml", "Tutor.js", "i18n/en.json", "data/course.json"]) assert.ok(existsSync(join(h.dest, f)), f);
  for (const f of ["test", "tools", "install.sh", ".git"]) assert.ok(!existsSync(join(h.dest, f)), f);
  assert.deepEqual(readdirSync(h.plugins), [ID]);
  assert.match(h.calls(), /bar put/);
});

test("install: replaces an older copy, and --no-bar leaves the bar alone", (t) => {
  const h = home(t);
  h.old();
  const r = h.run({}, "--no-bar");
  assert.equal(r.status, 0, r.stderr);
  assert.notEqual(version(h.dest), "0.0.1");
  assert.ok(!existsSync(join(h.dest, "Gone.qml")));
  assert.deepEqual(readdirSync(h.plugins), [ID]);
  assert.doesNotMatch(h.calls(), /bar put/);
});

test("install: a failed validation or copy leaves the installed plugin as it was", (t) => {
  for (const broken of ["validate", "rsync"]) {
    const h = home(t);
    h.old();
    if (broken === "rsync") h.tool("rsync", "exit 23");
    const r = h.run(broken === "validate" ? { VALIDATE_EXIT: "1" } : {});
    assert.notEqual(r.status, 0, broken);
    assert.equal(version(h.dest), "0.0.1", broken);
    assert.ok(existsSync(join(h.dest, "Gone.qml")), broken);
    assert.deepEqual(readdirSync(h.plugins), [ID], broken);
  }
});

test("install: a failed swap puts the old copy back", (t) => {
  const h = home(t);
  h.old();
  h.tool("mv", `[[ "$*" == */new\\ * ]] && exit 1; exec /usr/bin/mv "$@"`);
  assert.notEqual(h.run().status, 0);
  assert.equal(version(h.dest), "0.0.1");
  assert.deepEqual(readdirSync(h.plugins), [ID]);
});

test("install: a second run is refused while one is going, and the first still finishes", async (t) => {
  const h = home(t);
  h.old();
  // The first run waits inside validation until it is told to go on.
  h.tool("omarchy", `[[ $1 == plugin ]] || exit 0; touch "${h.root}/waiting"; until [[ -e "${h.root}/go" || ! -e "${h.root}" ]]; do sleep 0.02; done`);
  const first = spawn("bash", [script, "--no-bar"], { env: h.env });
  const ended = new Promise((done) => first.on("close", done));
  t.after(() => first.kill("SIGKILL"));
  await until(() => existsSync(join(h.root, "waiting")));
  const second = h.run({}, "--no-bar");
  assert.equal(second.status, 1);
  assert.match(second.stderr, /another install is running/);
  assert.equal(version(h.dest), "0.0.1");
  writeFileSync(join(h.root, "go"), "");
  assert.equal(await ended, 0);
  assert.notEqual(version(h.dest), "0.0.1");
  assert.deepEqual(readdirSync(h.plugins), [ID]);
  // The lock ends with the run.
  assert.equal(h.run({}, "--no-bar").status, 0);
});

test("install: many runs at once leave one whole copy and nothing else", async (t) => {
  const h = home(t);
  h.old();
  const codes = await Promise.all(Array.from({ length: 6 }, () => new Promise((done) => spawn("bash", [script, "--no-bar"], { env: h.env }).on("close", done))));
  assert.ok(codes.includes(0) && codes.every((c) => c === 0 || c === 1), String(codes));
  assert.notEqual(version(h.dest), "0.0.1");
  assert.ok(existsSync(join(h.dest, "data/course.json")));
  assert.deepEqual(readdirSync(h.plugins), [ID]);
});

test("install: the old copy is kept if the swap fails and something else took its place", (t) => {
  const h = home(t);
  h.old();
  h.tool("mv", `if [[ "$*" == */new\\ * ]]; then mkdir "${h.dest}"; touch "${h.dest}/theirs"; exit 1; fi; exec /usr/bin/mv "$@"`);
  const r = h.run();
  assert.notEqual(r.status, 0);
  assert.deepEqual(readdirSync(h.dest), ["theirs"]);
  const kept = r.stderr.match(/previous copy is kept in (.+)/)[1];
  assert.equal(version(kept), "0.0.1");
  assert.ok(existsSync(join(kept, "Gone.qml")));
});

test("install: stopped between the two moves, the old copy goes back", (t) => {
  const h = home(t);
  h.old();
  h.tool("mv", `if [[ "$*" == */new\\ * ]]; then kill -TERM $PPID; exit 0; fi; exec /usr/bin/mv "$@"`);
  assert.equal(h.run().status, 130);
  assert.equal(version(h.dest), "0.0.1");
  assert.deepEqual(readdirSync(h.plugins), [ID]);
});

test("install: refuses a folder that isn't its own copy", (t) => {
  const cases = {
    "another plugin": (d) => { mkdirSync(d); writeFileSync(join(d, "manifest.json"), '{"id":"someone.else"}'); },
    "no manifest": (d) => { mkdirSync(d); writeFileSync(join(d, "keep.txt"), "mine"); },
    "a git clone": (d) => { mkdirSync(join(d, ".git"), { recursive: true }); writeFileSync(join(d, "manifest.json"), JSON.stringify({ id: ID })); },
    "a symlink": (d) => symlinkSync(tmpdir(), d),
    "a file": (d) => writeFileSync(d, "mine"),
  };
  for (const [name, make] of Object.entries(cases)) {
    const h = home(t);
    make(h.dest);
    const before = name === "a file" ? null : readdirSync(h.dest).sort();
    const r = h.run();
    assert.equal(r.status, 1, name);
    assert.match(r.stderr, /install\.sh: /, name);
    if (before && name !== "a symlink") assert.deepEqual(readdirSync(h.dest).sort(), before, name);
    assert.deepEqual(readdirSync(h.plugins), [ID], name);
    assert.equal(h.calls(), "", name);
  }
});
