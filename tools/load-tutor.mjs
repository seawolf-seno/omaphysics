// Loads the QML JavaScript library Tutor.js into Node (for tests and tools).
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const src = readFileSync(fileURLToPath(new URL("../Tutor.js", import.meta.url)), "utf8").replace(/^\.pragma library\s*$/m, "");
const names = [...src.matchAll(/^(?:function|var)\s+([A-Za-z_]\w*)/gm)].map((m) => m[1]);
export const T = new Function(`${src}\nreturn { ${names.join(", ")} };`)();
