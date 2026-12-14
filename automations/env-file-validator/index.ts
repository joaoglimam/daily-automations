import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs, parseEnv } from "node:util";

const USAGE = "Usage: index.ts [--env <file>] (--required <KEY,KEY> | --example <file>)";

export type EnvReport = { missing: string[]; empty: string[] };

type Options = { env: string; required: string } | { env: string; example: string };

function parseContent(content: string): Map<string, string> {
  // Some Windows editors add a byte order mark, which would become part of the first key.
  const values = parseEnv(content.replace(/^﻿/, ""));
  return new Map(Object.entries(values).map(([key, value]) => [key, value ?? ""]));
}

export function checkEnv(content: string, required: string[]): EnvReport {
  const values = parseContent(content);
  return {
    missing: required.filter((key) => !values.has(key)),
    empty: required.filter((key) => values.get(key)?.trim() === ""),
  };
}

function readOptions(args: string[]): Options {
  const { values } = parseArgs({
    args,
    options: {
      env: { type: "string", default: ".env" },
      required: { type: "string" },
      example: { type: "string" },
    },
  });
  const { env, required, example } = values;
  if (required !== undefined && example === undefined) return { env, required };
  if (example !== undefined && required === undefined) return { env, example };
  throw new Error("Use either --required or --example.");
}

function requiredKeys(options: Options): string[] {
  const keys =
    "required" in options
      ? options.required.split(",").map((key) => key.trim()).filter((key) => key !== "")
      : [...parseContent(readFileSync(options.example, "utf8")).keys()];
  if (keys.length === 0) throw new Error("The list of required keys is empty.");
  return keys;
}

export function main(args: string[]): number {
  try {
    const options = readOptions(args);
    const required = requiredKeys(options);
    const { missing, empty } = checkEnv(readFileSync(options.env, "utf8"), required);

    // Print key names only: values may be secrets and this output ends up in CI logs.
    for (const key of missing) console.log(`MISSING  ${key}`);
    for (const key of empty) console.log(`EMPTY    ${key}`);
    if (missing.length + empty.length > 0) return 1;

    console.log(`OK: ${required.length} required keys are set`);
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
