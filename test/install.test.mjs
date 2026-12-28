// install.sh against a scratch home, with stand-ins for the omarchy commands.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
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
  return {
    root, plugins, dest, tool,
    old() {
      mkdirSync(dest);
      writeFileSync(join(dest, "manifest.json"), JSON.stringify({ id: ID, version: "0.0.1" }));
      writeFileSync(join(dest, "Gone.qml"), "old");
    },
    run: (env = {}, ...args) => spawnSync("bash", [script, ...args], {
      encoding: "utf8", env: { ...process.env, HOME: root, XDG_CONFIG_HOME: join(root, "config"), PATH: `${bin}:${process.env.PATH}`, ...env },
    }),
    calls: () => (existsSync(join(root, "calls")) ? readFileSync(join(root, "calls"), "utf8") : ""),
  };
}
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
