import { readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const USAGE =
  "Usage: index.ts <major|minor|patch> (<version> | --file <package.json> [--dry-run])";

export type Bump = "major" | "minor" | "patch";

type Options =
  | { bump: Bump; version: string }
  | { bump: Bump; file: string; dryRun: boolean };

function isBump(value: string | undefined): value is Bump {
  return value === "major" || value === "minor" || value === "patch";
}

export function bumpVersion(version: string, bump: Bump): string {
  // Semantic Versioning does not allow leading zeros, so 01.2.3 is not a version.
  const match = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/.exec(version);
  if (!match) throw new Error(`Invalid version "${version}": expected MAJOR.MINOR.PATCH.`);
  const [major, minor, patch] = match.slice(1).map(Number) as [number, number, number];
  switch (bump) {
    case "major":
      return `${major + 1}.0.0`;
    case "minor":
      return `${major}.${minor + 1}.0`;
    case "patch":
      return `${major}.${minor}.${patch + 1}`;
  }
}

function readVersion(content: string): string {
  // Some Windows editors add a byte order mark, which JSON.parse does not accept.
  const data = JSON.parse(content.replace(/^﻿/, "")) as { version?: unknown } | null;
  if (typeof data?.version !== "string") throw new Error("The file has no version text.");
  return data.version;
}

export function bumpPackageJson(content: string, bump: Bump): { version: string; content: string } {
  const version = bumpVersion(readVersion(content), bump);
  // Edit the text instead of using JSON.stringify, which would reformat the whole file.
  // A nested "version" can look the same, so keep the edit that changes the top-level one.
  for (const match of content.matchAll(/("version"\s*:\s*")([^"]*)"/g)) {
    const start = match.index + match[1]!.length;
    const edited = content.slice(0, start) + version + content.slice(start + match[2]!.length);
    if (readVersion(edited) === version) return { version, content: edited };
  }
  throw new Error("Could not find the version in the file.");
}

function readOptions(args: string[]): Options {
  const { values, positionals } = parseArgs({
    args,
    allowPositionals: true,
    options: { file: { type: "string" }, "dry-run": { type: "boolean", default: false } },
  });
  const [bump, version, ...extra] = positionals;
  const { file, "dry-run": dryRun } = values;
  if (!isBump(bump)) throw new Error("The first argument must be major, minor or patch.");
  if (extra.length > 0) throw new Error("Too many arguments.");
  if (file !== undefined && version === undefined) return { bump, file, dryRun };
  if (version !== undefined && file === undefined && !dryRun) return { bump, version };
  throw new Error("Use either a version or --file; --dry-run needs --file.");
}

export function main(args: string[]): number {
  try {
    const options = readOptions(args);
    if ("version" in options) {
      console.log(bumpVersion(options.version, options.bump));
      return 0;
    }
    const result = bumpPackageJson(readFileSync(options.file, "utf8"), options.bump);
    if (!options.dryRun) writeFileSync(options.file, result.content);
    // Print only the version, so a pipeline can capture it in a variable.
    console.log(result.version);
    return 0;
  } catch (error) {
    console.error(`${error instanceof Error ? error.message : String(error)}\n${USAGE}`);
    return 2;
  }
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
