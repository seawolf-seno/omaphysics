// A fingerprint of everything in a question that a proof or a teacher's review depends on.
// The same rule as omaphysics-proofs/tools/lib.mjs; the import fails if they ever differ.
import { createHash } from "node:crypto";

export const questionPrint = (q) => createHash("sha256").update(JSON.stringify([
  q.type, q.prompt, q.answer ?? null, q.tolerance ?? null, q.variables ?? null, q.domain ?? null,
  (q.commonErrors || []).map((e) => e.value ?? e.expr),
  (q.choices || []).map((c) => [c.id, c.html]), q.correct ?? null, q.correctIds ?? null,
  q.items ?? null, q.correctOrder ?? null, q.left ?? null, q.right ?? null, q.pairs ?? null,
])).digest("hex").slice(0, 16);
