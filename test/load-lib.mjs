// Loads one of the plugin's QML JavaScript libraries (Tutor.js, Sims.js,
// Plot.js) into Node for testing.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

export function load(name) {
  const src = readFileSync(fileURLToPath(new URL(`../${name}`, import.meta.url)), "utf8").replace(/^\.pragma library\s*$/m, "");
  const names = [...src.matchAll(/^(?:function|var)\s+([A-Za-z_]\w*)/gm)].map((m) => m[1]);
  return new Function(`${src}\nreturn { ${names.join(", ")} };`)();
}
