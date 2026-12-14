import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { checkEnv, main } from "./index.ts";

describe("checkEnv", () => {
  it("reports keys that are not in the file as missing", () => {
    expect(checkEnv("DB_HOST=db.example.com", ["DB_HOST", "DB_USER"]).missing).toEqual(["DB_USER"]);
  });

  it.each(["API_KEY=", 'API_KEY=""', 'API_KEY="  "', "API_KEY= # fill me in"])(
    "reports %s as empty, not missing",
    (line) => {
      expect(checkEnv(line, ["API_KEY"])).toEqual({ missing: [], empty: ["API_KEY"] });
    },
  );

  it("treats a commented-out key as missing", () => {
    expect(checkEnv("# API_KEY=test-only", ["API_KEY"]).missing).toEqual(["API_KEY"]);
  });

  it("finds the first key of a file saved with a byte order mark", () => {
    expect(checkEnv("﻿DB_HOST=db.example.com", ["DB_HOST"]).missing).toEqual([]);
  });

  it("does not mistake built-in object properties for keys", () => {
    expect(checkEnv("", ["constructor"]).missing).toEqual(["constructor"]);
  });
});

describe("main", () => {
  let folder: string;
  let output: string[];

  const write = (name: string, content: string): string => {
    const path = join(folder, name);
    writeFileSync(path, content);
    return path;
  };

  beforeEach(() => {
    folder = mkdtempSync(join(tmpdir(), "env-file-validator-"));
    output = [];
    vi.spyOn(console, "log").mockImplementation((line: string) => void output.push(line));
    vi.spyOn(console, "error").mockImplementation((line: string) => void output.push(line));
  });

  afterEach(() => {
    vi.restoreAllMocks();
    rmSync(folder, { recursive: true });
  });

  it("returns 0 when every required key has a value", () => {
    const env = write(".env", "DB_HOST=db.example.com\nDB_USER=app\n");
    expect(main(["--env", env, "--required", "DB_HOST, DB_USER"])).toBe(0);
    expect(output).toEqual(["OK: 2 required keys are set"]);
  });

  it("returns 1 and lists each problem", () => {
    const env = write(".env", "DB_HOST=db.example.com\nAPI_KEY=\n");
    expect(main(["--env", env, "--required", "DB_HOST,DB_USER,API_KEY"])).toBe(1);
    expect(output).toEqual(["MISSING  DB_USER", "EMPTY    API_KEY"]);
  });

  it("takes the required keys from an example file", () => {
    const env = write(".env", "DB_HOST=db.example.com\n");
    const example = write(".env.example", "# Database\nDB_HOST=\nDB_USER=\n");
    expect(main(["--env", env, "--example", example])).toBe(1);
    expect(output).toEqual(["MISSING  DB_USER"]);
  });

  it("never prints values", () => {
    const env = write(".env", "API_KEY=test-only-secret\n");
    main(["--env", env, "--required", "API_KEY,DB_USER"]);
    expect(output).toEqual(["MISSING  DB_USER"]);
  });

  it("returns 2 when the file does not exist", () => {
    expect(main(["--env", join(folder, "nope.env"), "--required", "DB_HOST"])).toBe(2);
    expect(output.join()).toContain("nope.env");
  });

  it.each([
    ["no source of required keys", []],
    ["both sources", ["--required", "A", "--example", ".env.example"]],
    ["an empty key list", ["--required", " , "]],
    ["an unknown option", ["--required", "A", "--wrong"]],
  ])("returns 2 for %s", (_name, args) => {
    const env = write(".env", "A=1\n");
    expect(main(["--env", env, ...args])).toBe(2);
    expect(output.join()).toContain("Usage:");
  });
});
