import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { z } from "zod";

const USAGE = "Usage: node index.ts FILE.json [FILE.json ...]";

const NAME = /^[a-z][a-z0-9-]*$/;
const PORT = z.number().int().min(1).max(65535);

// The contract for a service config. strictObject rejects unknown keys,
// because "replica" instead of "replicas" is a typo that would be ignored.
export const ConfigSchema = z
  .strictObject({
    service: z.string().regex(NAME, "use lowercase letters, digits and hyphens"),
    environment: z.enum(["dev", "test", "prod"]),
    port: PORT,
    replicas: z.number().int().min(1).max(20),
    database: z.strictObject({
      host: z.string().min(1),
      port: PORT,
      name: z.string().regex(NAME, "use lowercase letters, digits and hyphens"),
    }),
    features: z.array(z.string()).default([]),
    logLevel: z.enum(["debug", "info", "warn", "error"]).default("info"),
  })
  // A rule across two fields: runs only when the fields themselves are valid.
  .refine((config) => config.environment !== "prod" || config.replicas >= 2, {
    path: ["replicas"],
    message: "prod needs at least 2 replicas",
  });

// The TypeScript type comes from the schema, so the two can never disagree.
export type Config = z.infer<typeof ConfigSchema>;

export type Result = { ok: true; config: Config } | { ok: false; errors: string[] };

/** ["database", "port"] -> "database.port", ["features", 1] -> "features[1]". */
export function formatPath(path: PropertyKey[]): string {
  if (path.length === 0) return "(root)";
  return path
    .map((key, index) => (typeof key === "number" ? `[${key}]` : `${index ? "." : ""}${String(key)}`))
    .join("");
}

export function validateConfig(text: string): Result {
  let data: unknown;
  try {
    data = JSON.parse(text);
  } catch (error) {
    return { ok: false, errors: [`(root): invalid JSON (${(error as Error).message})`] };
  }

  // safeParse collects every issue instead of stopping at the first one.
  const parsed = ConfigSchema.safeParse(data);
  if (parsed.success) return { ok: true, config: parsed.data };
  return {
    ok: false,
    errors: parsed.error.issues.map((issue) => `${formatPath(issue.path)}: ${issue.message}`),
  };
}

export function main(args: string[]): number {
  if (args.length === 0 || args.some((arg) => arg.startsWith("-"))) {
    console.error(USAGE);
    return 2;
  }

  let allValid = true;
  for (const file of args) {
    let result: Result;
    try {
      result = validateConfig(readFileSync(file, "utf8"));
    } catch (error) {
      result = { ok: false, errors: [`(file): cannot read file (${(error as Error).message})`] };
    }

    if (result.ok) {
      console.log(`OK    ${file}`);
    } else {
      allValid = false;
      console.log(`FAIL  ${file}`);
      for (const error of result.errors) console.log(`      ${error}`);
    }
  }
  return allValid ? 0 : 1;
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
