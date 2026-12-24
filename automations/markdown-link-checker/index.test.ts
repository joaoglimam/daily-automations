import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { findLinks, main } from "./index.ts";

describe("findLinks", () => {
  it("finds inline links and images with their line numbers", () => {
    const markdown = "# Title\n\nSee [setup](docs/setup.md) and\n![diagram](img/flow.png \"Flow\").";
    expect(findLinks(markdown)).toEqual([
      { line: 3, target: "docs/setup.md" },
      { line: 4, target: "img/flow.png" },
    ]);
  });

  it("finds several links on one line and links with angle brackets", () => {
    expect(findLinks("[a](a.md) [b](<my file.md>)").map((link) => link.target)).toEqual([
      "a.md",
      "my file.md",
    ]);
  });

  it("ignores links inside code fences and inline code", () => {
    const markdown = "```md\n[x](missing.md)\n```\nUse `[y](also-missing.md)` here.\n[z](real.md)";
    expect(findLinks(markdown)).toEqual([{ line: 5, target: "real.md" }]);
  });
});

describe("main", () => {
  let folder: string;
  let output: string[];
  let errors: string[];

  const write = (name: string, content: string): void => {
    const path = join(folder, name);
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, content);
  };

  beforeEach(() => {
    folder = mkdtempSync(join(tmpdir(), "link-checker-"));
    output = [];
    errors = [];
    vi.spyOn(console, "log").mockImplementation((line: string) => output.push(line));
    vi.spyOn(console, "error").mockImplementation((line: string) => errors.push(line));
  });

  afterEach(() => {
    vi.restoreAllMocks();
    rmSync(folder, { recursive: true, force: true });
  });

  it("returns 0 when every relative link points to a file that exists", async () => {
    write("README.md", "[guide](docs/guide.md#install) [home](https://example.com) [top](#title)");
    write("docs/guide.md", "Back to [readme](../README.md?plain=1). Mail [us](mailto:ops@example.com).");

    expect(await main([folder])).toBe(0);
    expect(output).toEqual(["OK: 2 files, 2 relative links checked"]);
  });

  it("returns 1 and lists every broken link with file and line", async () => {
    write("README.md", "Intro\n[guide](docs/missing.md)\n![logo](img/logo.png)");
    write("docs/guide.md", "[old](../OLD.md)");

    expect(await main([folder])).toBe(1);
    expect(output).toEqual([
      `${join(folder, "README.md")}:2  docs/missing.md`,
      `${join(folder, "README.md")}:3  img/logo.png`,
      `${join(folder, "docs", "guide.md")}:1  ../OLD.md`,
      "3 broken links in 2 files (3 relative links checked)",
    ]);
  });

  it("decodes percent-encoded names", async () => {
    write("README.md", "[notes](my%20notes.md)");
    write("my notes.md", "notes");

    expect(await main([folder])).toBe(0);
  });

  it("skips node_modules and .git folders", async () => {
    write("README.md", "ok");
    write("node_modules/pkg/README.md", "[x](missing.md)");
    write(".git/notes.md", "[x](missing.md)");

    expect(await main([folder])).toBe(0);
    expect(output).toEqual(["OK: 1 files, 0 relative links checked"]);
  });

  it("accepts single files as arguments", async () => {
    write("a.md", "[b](b.md)");
    write("c.md", "[missing](nope.md)");

    expect(await main([join(folder, "a.md")])).toBe(1);
    expect(output[0]).toBe(`${join(folder, "a.md")}:1  b.md`);
  });

  it("returns 2 for a path that does not exist or has no Markdown files", async () => {
    expect(await main([join(folder, "nope")])).toBe(2);
    expect(errors[0]).toContain("nope");

    write("notes.txt", "not markdown");
    expect(await main([folder])).toBe(2);
    expect(errors[1]).toContain("No Markdown files");
  });

  it("returns 2 for an unknown option", async () => {
    expect(await main(["--nope"])).toBe(2);
  });
});
