import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs, parseEnv } from "node:util";
import { z } from "zod";

const USAGE = "Usage: index.ts [--env-file FILE]";

type Env = Record<string, string | undefined>;

// "is required" for a missing variable; zod's own message for a value of the wrong kind.
const required = { error: (issue: { input: unknown }) => (issue.input === undefined ? "is required" : undefined) };

const flag = z
  .enum(["true", "false", "1", "0", "yes", "no"], { error: "use true/false, 1/0 or yes/no" })
  .transform((value) => ["true", "1", "yes"].includes(value));

const list = z
  .string()
  .transform((value) => value.split(",").map((item) => item.trim()).filter((item) => item !== ""))
  .pipe(z.array(z.url({ error: "every item must be a URL" })));

// Every variable the app reads, its type and its default. Environment variables are always
// text, so numbers, flags and lists are converted here, once, at startup.
const ConfigSchema = z.object({
  APP_NAME: z.string().regex(/^[a-z][a-z0-9-]*$/, "use lowercase letters, digits and hyphens").default("inventory-api"),
  PORT: z.coerce.number().int().min(1).max(65535).default(8080),
  LOG_LEVEL: z.enum(["debug", "info", "warn", "error"]).default("info"),
  DATABASE_URL: z.string(required).regex(/^postgres(ql)?:\/\/\S+$/, "must be a postgres:// URL"),
  API_TOKEN: z.string(required).min(20, "must have at least 20 characters"),
  ALLOWED_ORIGINS: list.default([]),
  ENABLE_METRICS: flag.default(false),
});

// The type comes from the schema, so the code and the checks can never disagree.
export type AppConfig = z.infer<typeof ConfigSchema>;
export type LoadResult = { ok: true; config: AppConfig } | { ok: false; errors: string[] };

const SECRET_KEYS: ReadonlySet<keyof AppConfig> = new Set(["API_TOKEN"]);
const KEYS = Object.keys(ConfigSchema.shape) as (keyof AppConfig)[];

export function loadConfig(env: Env): LoadResult {
  // Read only the known keys, and treat VAR= (empty) as not set, so the default applies.
  const input = Object.fromEntries(KEYS.map((key) => [key, env[key] === "" ? undefined : env[key]]));
  const parsed = ConfigSchema.safeParse(input);
  if (parsed.success) return { ok: true, config: parsed.data };
  // The messages name the variable and the rule, never the value: it may be a secret.
  return { ok: false, errors: parsed.error.issues.map((issue) => `${issue.path.join(".")}: ${issue.message}`) };
}

/** A copy that is safe to log: secrets become ****, and so do passwords inside URLs. */
export function redact(config: AppConfig): Record<keyof AppConfig, unknown> {
  const safe = {} as Record<keyof AppConfig, unknown>;
  for (const key of KEYS) {
    const value = config[key];
    if (SECRET_KEYS.has(key)) safe[key] = "****";
    else if (typeof value === "string") safe[key] = value.replace(/^([a-z][a-z0-9+.-]*:\/\/[^:/@\s]+:)[^@\s]+@/i, "$1****@");
    else safe[key] = value;
  }
  return safe;
}

function show(value: unknown): string {
  if (Array.isArray(value)) return value.length > 0 ? value.join(", ") : "(none)";
  return String(value);
}

export function main(args: string[], env: Env = process.env): number {
  let merged: Env;
  try {
    const { values } = parseArgs({ args, options: { "env-file": { type: "string" } } });
    const file = values["env-file"];
    // Real environment variables win over the file, as with dotenv and docker compose.
    merged = file === undefined ? env : { ...parseEnv(readFileSync(file, "utf8")), ...env };
  } catch (error) {
    console.error(`${error instanceof Error ? error.message : String(error)}\n${USAGE}`);
    return 2;
  }

  const result = loadConfig(merged);
  if (!result.ok) {
    console.error("Invalid configuration:");
    for (const error of result.errors) console.error(`  ${error}`);
    return 1;
  }
  for (const [key, value] of Object.entries(redact(result.config))) {
    console.log(`${key.padEnd(15)} = ${show(value)}`);
  }
  return 0;
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
