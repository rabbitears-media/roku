// The replay fingerprint: a hash of what an older server checks of a queued
// write, from the spec. Each operation counts with its method, path,
// operationId, parameters and request body, every $ref resolved; prose
// (description, summary, example) does not count, so rewording a schema
// leaves the hash alone.
import { createHash } from "node:crypto";
import { parse } from "yaml";

const prose = new Set(["description", "summary", "example", "examples", "externalDocs"]);

// ops is [[method, path]], as apiOperations() gives them.
export function replayFingerprint(yaml, ops) {
  const spec = parse(yaml);
  const shapes = ops.map(([method, path]) => {
    const item = spec.paths?.[path];
    const op = item?.[method.toLowerCase()];
    if (!op) throw new Error(`the spec has no ${method} ${path}`);
    const parameters = [...(item.parameters ?? []), ...(op.parameters ?? [])].map((p) => resolve(spec, p, []));
    parameters.sort((a, b) => `${a.in} ${a.name}`.localeCompare(`${b.in} ${b.name}`));
    return { method, path, operationId: op.operationId, parameters, requestBody: resolve(spec, op.requestBody ?? null, []) };
  });
  shapes.sort((a, b) => a.operationId.localeCompare(b.operationId));
  return createHash("sha256").update(canonical(shapes)).digest("hex");
}

// v with every local $ref replaced by what it names; a schema that names
// itself, through any chain, keeps that inner $ref. named is set on a
// properties map, whose keys are property names, never prose.
function resolve(spec, v, seen, named = false) {
  if (Array.isArray(v)) return v.map((x) => resolve(spec, x, seen));
  if (v === null || typeof v !== "object") return v;
  if (typeof v.$ref === "string") {
    if (seen.includes(v.$ref)) return { $ref: v.$ref };
    const target = v.$ref
      .replace(/^#\//, "")
      .split("/")
      .reduce((o, k) => o?.[k.replaceAll("~1", "/").replaceAll("~0", "~")], spec);
    if (target === undefined) throw new Error(`the spec has no ${v.$ref}`);
    const { $ref, ...siblings } = v;
    return resolve(spec, { ...target, ...siblings }, [...seen, $ref]);
  }
  return Object.fromEntries(
    Object.entries(v)
      .filter(([k]) => named || !prose.has(k))
      .map(([k, x]) => [k, resolve(spec, x, seen, k === "properties" && !named)]),
  );
}

function canonical(v) {
  if (Array.isArray(v)) return `[${v.map(canonical).join(",")}]`;
  if (v === null || typeof v !== "object") return JSON.stringify(v);
  return `{${Object.keys(v)
    .sort()
    .map((k) => `${JSON.stringify(k)}:${canonical(v[k])}`)
    .join(",")}}`;
}
