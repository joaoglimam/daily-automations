import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { loadConfig, main, redact, type AppConfig } from "./index.ts";

// Fake environment, test-only values.
const TOKEN = "test-only-token-0123456789abcdef";
const VALID = {
  DATABASE_URL: "postgres://app:test-only-pass@db.example.com:5432/inventory",
  API_TOKEN: TOKEN,
};

describe("loadConfig", () => {
  it("fills the defaults and converts the types", () => {
    const result = loadConfig(VALID);
    expect(result).toEqual({
      ok: true,
      config: {
        APP_NAME: "inventory-api",
        PORT: 8080,
        LOG_LEVEL: "info",
        DATABASE_URL: VALID.DATABASE_URL,
        API_TOKEN: TOKEN,
        ALLOWED_ORIGINS: [],
        ENABLE_METRICS: false,
      },
    });
  });

  it("reads numbers, booleans and comma-separated lists from text", () => {
    const result = loadConfig({
      ...VALID,
      PORT: "9090",
      ENABLE_METRICS: "yes",
      ALLOWED_ORIGINS: "https://app.example.com, https://admin.example.com",
    });
    expect(result.ok && result.config.PORT).toBe(9090);
    expect(result.ok && result.config.ENABLE_METRICS).toBe(true);
    expect(result.ok && result.config.ALLOWED_ORIGINS).toEqual(["https://app.example.com", "https://admin.example.com"]);
  });

  it("lists every problem at once, without the secret values", () => {
    const result = loadConfig({
      PORT: "99999",
      LOG_LEVEL: "verbose",
      ENABLE_METRICS: "maybe",
      DATABASE_URL: "mysql://db.example.com/app",
      API_TOKEN: "short-secret",
    });
    expect(result.ok).toBe(false);
    if (result.ok) return;
    expect(result.errors.map((error) => error.split(":")[0])).toEqual([
      "PORT",
      "LOG_LEVEL",
      "DATABASE_URL",
      "API_TOKEN",
      "ENABLE_METRICS",
    ]);
    expect(result.errors.join("\n")).not.toContain("short-secret");
  });

  it("reports missing required variables", () => {
    const result = loadConfig({});
    expect(result.ok).toBe(false);
    if (!result.ok) expect(result.errors).toEqual(["DATABASE_URL: is required", "API_TOKEN: is required"]);
  });

  it("treats an empty variable as missing, so the default applies", () => {
    const result = loadConfig({ ...VALID, PORT: "", LOG_LEVEL: "" });
    expect(result.ok && result.config.PORT).toBe(8080);
    expect(result.ok && result.config.LOG_LEVEL).toBe("info");
  });
});

describe("redact", () => {
  it("hides secrets and the password inside URLs", () => {
    const result = loadConfig(VALID);
    if (!result.ok) throw new Error("expected a valid config");
    const safe = redact(result.config);
    expect(safe.API_TOKEN).toBe("****");
    expect(safe.DATABASE_URL).toBe("postgres://app:****@db.example.com:5432/inventory");
    expect(safe.PORT).toBe(8080);
    expect(JSON.stringify(safe)).not.toContain("test-only-pass");
  });

  it("keeps the type of the config", () => {
    const config: AppConfig = { ...(loadConfig(VALID) as { ok: true; config: AppConfig }).config };
    expect(Object.keys(redact(config))).toEqual(Object.keys(config));
  });
});

describe("main", () => {
  let output: string[];
  let errors: string[];
  let folder: string;

  beforeEach(() => {
    output = [];
    errors = [];
    folder = mkdtempSync(join(tmpdir(), "env-config-"));
    vi.spyOn(console, "log").mockImplementation((line: string) => output.push(line));
    vi.spyOn(console, "error").mockImplementation((line: string) => errors.push(line));
  });

  afterEach(() => {
    vi.restoreAllMocks();
    rmSync(folder, { recursive: true, force: true });
  });

  it("prints the redacted config and returns 0", () => {
    expect(main([], VALID)).toBe(0);
    const printed = output.join("\n");
    expect(printed).toContain("API_TOKEN       = ****");
    expect(printed).toContain("PORT            = 8080");
    expect(printed).not.toContain(TOKEN);
  });

  it("returns 1 and lists the problems for an invalid environment", () => {
    expect(main([], { API_TOKEN: TOKEN })).toBe(1);
    expect(errors).toEqual(["Invalid configuration:", "  DATABASE_URL: is required"]);
  });

  it("reads an env file, and real variables win over it", () => {
    const file = join(folder, ".env");
    writeFileSync(file, `DATABASE_URL=${VALID.DATABASE_URL}\nAPI_TOKEN=${TOKEN}\nPORT=7000\n`);
    expect(main(["--env-file", file], { PORT: "7001" })).toBe(0);
    expect(output.join("\n")).toContain("PORT            = 7001");
  });

  it("returns 2 for a missing env file or an unknown option", () => {
    expect(main(["--env-file", join(folder, "missing.env")], {})).toBe(2);
    expect(main(["--nope"], {})).toBe(2);
  });
});
