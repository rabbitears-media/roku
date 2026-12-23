// Writes open-source.json, the Credits page's list of the third-party
// components the package ships, from third-party.json: each component's
// name, version, SPDX license and license text, alphabetical ignoring case.
// A component is { name, version, license, licenseFile, package?, paths? }:
// licenseFile is the license text's path from the project root; package, the
// npm package it is built from, whose installed version must be the one
// listed; paths, the shipped files or directories (ending in /) it is.
// `node scripts/open-source.mjs <dir>` writes <dir>/open-source.json.
import { existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const SPDX = /^[A-Za-z0-9.+-]+(?: (?:AND|OR|WITH) [A-Za-z0-9.+-]+)*$/;
const VENDOR_DIR = /^(vendor|vendored|third[-_]party|node_modules)$/i;
const LICENSED = /SPDX-License-Identifier|Permission is hereby granted|Licensed under the|Redistribution and use in source|Copyright \(c\)|\u00a9/i;

export function openSource(root, components) {
  const names = new Set();
  const list = components.map((c) => {
    for (const key of ["name", "version", "license", "licenseFile"]) if (typeof c[key] !== "string" || !c[key].trim()) throw new Error(`third-party component ${c.name ?? "?"}: ${key} is missing`);
    if (!SPDX.test(c.license)) throw new Error(`${c.name}: "${c.license}" is not an SPDX license expression`);
    if (names.has(c.name.toLowerCase())) throw new Error(`${c.name} is listed twice`);
    names.add(c.name.toLowerCase());
    if (c.package) {
      const installed = JSON.parse(readFileSync(join(root, "node_modules", c.package, "package.json"), "utf8")).version;
      if (installed !== c.version) throw new Error(`${c.name}: ${c.version} is listed but ${c.package} ${installed} is installed`);
    }
    const file = join(root, c.licenseFile);
    if (!existsSync(file)) throw new Error(`${c.name}: ${c.licenseFile} does not exist`);
    const text = readFileSync(file, "utf8").trim();
    if (!text) throw new Error(`${c.name}: ${c.licenseFile} is empty`);
    if (/[^\x00-\x7f]/.test(text)) throw new Error(`${c.name}: ${c.licenseFile} is not ASCII, which a Roku reads files as`);
    return { name: c.name, version: c.version, license: c.license, text };
  });
  return list.sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
}

// The roots the Makefile's zip command packs from the project.
function shippedRoots(root) {
  const roots = [];
  for (const [, args] of readFileSync(join(root, "Makefile"), "utf8").matchAll(/^\tzip -qr build\/rabbit-ears\.zip ([^\n]*)/gm))
    roots.push(...args.split(" -x")[0].trim().split(/\s+/));
  return roots;
}

// The files under a shipped root, which may be a file, relative to the project.
function filesUnder(root, top) {
  const full = join(root, top);
  if (!existsSync(full)) return [];
  if (!statSync(full).isDirectory()) return [top];
  return readdirSync(full, { withFileTypes: true, recursive: true })
    .filter((e) => e.isFile())
    .map((e) => relative(root, join(e.parentPath, e.name)));
}

// What the package ships that components does not list: a dependency of
// package.json, a file in a vendor directory, or a file saying it is licensed.
export function unlisted(root, components) {
  const problems = [];
  const packages = new Set(components.map((c) => c.package).filter(Boolean));
  const dependencies = JSON.parse(readFileSync(join(root, "package.json"), "utf8")).dependencies ?? {};
  for (const name of Object.keys(dependencies)) if (!packages.has(name)) problems.push(`package.json: dependency ${name}`);
  const paths = components.flatMap((c) => c.paths ?? []);
  const covered = (f) => paths.some((p) => (p.endsWith("/") ? f.startsWith(p) : f === p));
  for (const top of shippedRoots(root)) {
    for (const f of filesUnder(root, top)) {
      if (covered(f)) continue;
      if (f.split("/").some((s) => VENDOR_DIR.test(s))) problems.push(`${f}: a vendored file`);
      else if (LICENSED.test(readFileSync(join(root, f), "utf8").slice(0, 4096))) problems.push(`${f}: a licensed file`);
    }
  }
  return problems.sort();
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const root = new URL("..", import.meta.url).pathname;
  const out = process.argv[2];
  if (!out) {
    console.error("usage: node scripts/open-source.mjs <output directory>");
    process.exit(64);
  }
  const components = JSON.parse(readFileSync(join(root, "third-party.json"), "utf8"));
  const problems = unlisted(root, components);
  for (const p of problems) console.error(`third-party.json lacks ${p}`);
  if (problems.length) process.exit(1);
  mkdirSync(out, { recursive: true });
  writeFileSync(join(out, "open-source.json"), JSON.stringify(openSource(root, components)));
}
