import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { formatPath, main, validateConfig } from "./index.ts";

// Fake service config, test-only values.
const VALID = {
  service: "shop-api",
  environment: "prod",
  port: 8080,
  replicas: 3,
  database: { host: "db.prod.example.com", port: 5432, name: "shop" },
  features: ["login", "search"],
};

function json(value: unknown): string {
  return JSON.stringify(value);
}

describe("validateConfig", () => {
  it("accepts a valid config and fills in the defaults", () => {
    const result = validateConfig(json(VALID));
    expect(result.ok).toBe(true);
    if (result.ok) expect(result.config.logLevel).toBe("info");
  });

  it("lists every error, not only the first one", () => {
    const result = validateConfig(
      json({ ...VALID, port: 70000, environment: "qa", database: { ...VALID.database, port: "5432" } }),
    );
    expect(result.ok).toBe(false);
    if (!result.ok) {
      expect(result.errors).toHaveLength(3);
      expect(result.errors.map((error) => error.split(":")[0])).toEqual([
        "environment",
        "port",
        "database.port",
      ]);
    }
  });

  it("reports missing fields", () => {
    const noDatabase: Record<string, unknown> = { ...VALID };
    delete noDatabase.database;
    const result = validateConfig(json(noDatabase));
    expect(result.ok ? [] : result.errors).toEqual([expect.stringMatching(/^database: /)]);
  });

  it("reports the index of a bad array item", () => {
    const result = validateConfig(json({ ...VALID, features: ["login", 42] }));
    expect(result.ok ? [] : result.errors).toEqual([expect.stringMatching(/^features\[1\]: /)]);
  });

  it("rejects unknown keys, which are usually typos", () => {
    const result = validateConfig(json({ ...VALID, replica: 2 }));
    expect(result.ok ? [] : result.errors).toEqual([expect.stringContaining("replica")]);
  });

  it("needs at least 2 replicas in prod", () => {
    const result = validateConfig(json({ ...VALID, replicas: 1 }));
    expect(result.ok ? [] : result.errors).toEqual(["replicas: prod needs at least 2 replicas"]);
    expect(validateConfig(json({ ...VALID, environment: "dev", replicas: 1 })).ok).toBe(true);
  });

  it("reports invalid JSON as one error", () => {
    const result = validateConfig('{"service": "shop-api",}');
    expect(result.ok ? [] : result.errors).toEqual([expect.stringMatching(/^\(root\): invalid JSON/)]);
  });

  it("rejects a top level that is not an object", () => {
    const result = validateConfig("[]");
    expect(result.ok ? [] : result.errors).toEqual([expect.stringMatching(/^\(root\): /)]);
  });
});

describe("formatPath", () => {
  it.each([
    [[], "(root)"],
    [["port"], "port"],
    [["database", "pool", "max"], "database.pool.max"],
    [["features", 0], "features[0]"],
  ] as const)("formats %j as %s", (path, expected) => {
    expect(formatPath([...path])).toBe(expected);
  });
});

describe("main", () => {
  let dir: string;
  let output: string[];

  beforeEach(() => {
    dir = mkdtempSync(join(tmpdir(), "json-config-validator-"));
    output = [];
    vi.spyOn(console, "log").mockImplementation((line: string) => output.push(line));
    vi.spyOn(console, "error").mockImplementation((line: string) => output.push(line));
  });

  afterEach(() => {
    vi.restoreAllMocks();
    rmSync(dir, { recursive: true, force: true });
  });

  function file(name: string, content: string): string {
    const path = join(dir, name);
    writeFileSync(path, content);
    return path;
  }

  it("returns 0 when every file is valid", () => {
    const good = file("good.json", json(VALID));
    expect(main([good])).toBe(0);
    expect(output).toEqual([`OK    ${good}`]);
  });

  it("checks every file and returns 1 when any is invalid", () => {
    const bad = file("bad.json", json({ ...VALID, port: 0 }));
    const good = file("good.json", json(VALID));
    expect(main([bad, good])).toBe(1);
    expect(output[0]).toBe(`FAIL  ${bad}`);
    expect(output[1]).toMatch(/^ {6}port: /);
    expect(output[2]).toBe(`OK    ${good}`);
  });

  it("reports a file that cannot be read as invalid", () => {
    const missing = join(dir, "missing.json");
    expect(main([missing])).toBe(1);
    expect(output[0]).toBe(`FAIL  ${missing}`);
    expect(output[1]).toMatch(/cannot read file/);
  });

  it("returns 2 without files", () => {
    expect(main([])).toBe(2);
    expect(output.join("\n")).toMatch(/Usage:/);
  });
});
