import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { bumpPackageJson, bumpVersion, main } from "./index.ts";

describe("bumpVersion", () => {
  it.each([
    ["1.4.2", "major", "2.0.0"],
    ["1.4.2", "minor", "1.5.0"],
    ["1.4.2", "patch", "1.4.3"],
    ["0.9.9", "patch", "0.9.10"],
  ] as const)("bumps %s by %s to %s", (version, bump, expected) => {
    expect(bumpVersion(version, bump)).toBe(expected);
  });

  it.each(["", "1.2", "1.2.3.4", "v1.2.3", "01.2.3", "1.2.x", "1.0.0-beta.1", "1.2.3\n"])(
    "rejects %j",
    (version) => {
      expect(() => bumpVersion(version, "patch")).toThrow("Invalid version");
    },
  );
});

describe("bumpPackageJson", () => {
  it("changes only the version and keeps the formatting", () => {
    const content = '{\r\n\t"name": "demo",\r\n\t"version" : "1.4.2",\r\n\t"files": ["a", "b"]\r\n}\r\n';
    expect(bumpPackageJson(content, "minor")).toEqual({
      version: "1.5.0",
      content: content.replace("1.4.2", "1.5.0"),
    });
  });

  it("ignores a nested version that comes first", () => {
    const content = '{"config": {"version": "1.4.2"}, "version": "1.4.2"}';
    expect(bumpPackageJson(content, "patch").content).toBe(
      '{"config": {"version": "1.4.2"}, "version": "1.4.3"}',
    );
  });

  it("accepts a file saved with a byte order mark and keeps it", () => {
    expect(bumpPackageJson('﻿{"version": "1.4.2"}', "patch").content).toBe(
      '﻿{"version": "1.4.3"}',
    );
  });

  it.each(["{}", "null", "[]", '{"version": 1}', '{"config": {"version": "1.4.2"}}'])(
    "rejects %s, which has no version text",
    (content) => {
      expect(() => bumpPackageJson(content, "patch")).toThrow("no version");
    },
  );
});

describe("main", () => {
  const CONTENT = '{\n  "name": "demo",\n  "version": "1.4.2"\n}\n';
  let folder: string;
  let file: string;
  let stdout: string[];
  let stderr: string[];

  beforeEach(() => {
    folder = mkdtempSync(join(tmpdir(), "semver-bump-"));
    file = join(folder, "package.json");
    writeFileSync(file, CONTENT);
    stdout = [];
    stderr = [];
    vi.spyOn(console, "log").mockImplementation((line: string) => void stdout.push(line));
    vi.spyOn(console, "error").mockImplementation((line: string) => void stderr.push(line));
  });

  afterEach(() => {
    vi.restoreAllMocks();
    rmSync(folder, { recursive: true });
  });

  it("prints the new version of a version string", () => {
    expect(main(["minor", "1.4.2"])).toBe(0);
    expect(stdout).toEqual(["1.5.0"]);
  });

  it("updates the file and prints the new version", () => {
    expect(main(["major", "--file", file])).toBe(0);
    expect(stdout).toEqual(["2.0.0"]);
    expect(readFileSync(file, "utf8")).toBe(CONTENT.replace("1.4.2", "2.0.0"));
  });

  it("does not write the file with --dry-run", () => {
    expect(main(["major", "--file", file, "--dry-run"])).toBe(0);
    expect(stdout).toEqual(["2.0.0"]);
    expect(readFileSync(file, "utf8")).toBe(CONTENT);
  });

  it("returns 2 and keeps the file when it is not valid JSON", () => {
    writeFileSync(file, "{ broken");
    expect(main(["patch", "--file", file])).toBe(2);
    expect(readFileSync(file, "utf8")).toBe("{ broken");
  });

  it("returns 2 when the file does not exist", () => {
    expect(main(["patch", "--file", join(folder, "nope.json")])).toBe(2);
    expect(stderr.join()).toContain("nope.json");
  });

  it.each([
    ["no arguments", []],
    ["an unknown bump", ["huge", "1.4.2"]],
    ["no version and no file", ["patch"]],
    ["both a version and a file", ["patch", "1.4.2", "--file", "package.json"]],
    ["an extra argument", ["patch", "1.4.2", "1.4.3"]],
    ["--dry-run without a file", ["patch", "1.4.2", "--dry-run"]],
    ["an unknown option", ["patch", "1.4.2", "--wrong"]],
  ])("returns 2 for %s", (_name, args) => {
    expect(main(args)).toBe(2);
    expect(stdout).toEqual([]);
    expect(stderr.join()).toContain("Usage:");
  });
});
