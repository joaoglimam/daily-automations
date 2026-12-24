import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { main, runAll, runCommand, type Result } from "./index.ts";

// Real child processes: node runs the same on Linux and Windows. Single quotes inside
// the double-quoted script survive both sh and cmd.exe.
const node = (script: string): string => `"${process.execPath}" -e "${script}"`;

describe("runCommand", () => {
  it("returns the exit code and the combined output", async () => {
    const result = await runCommand(node("console.log('to stdout'); console.error('to stderr'); process.exit(3)"));
    expect(result.code).toBe(3);
    expect(result.timedOut).toBe(false);
    expect(result.output).toContain("to stdout");
    expect(result.output).toContain("to stderr");
    expect(result.durationMs).toBeGreaterThan(0);
  });

  it("returns 0 for a command that succeeds", async () => {
    expect((await runCommand(node("process.exit(0)"))).code).toBe(0);
  });

  it("stops a command that runs past the timeout and returns 124", async () => {
    const started = Date.now();
    const result = await runCommand(node("setTimeout(() => {}, 20000)"), { timeoutMs: 300 });
    expect(result.timedOut).toBe(true);
    expect(result.code).toBe(124);
    expect(Date.now() - started).toBeLessThan(10000);
  });

  it("returns a failure code when the command does not exist (127 in sh, 1 in cmd.exe)", async () => {
    const result = await runCommand("this-command-does-not-exist-12345");
    expect(result.code).not.toBe(0);
  });
});

describe("runAll", () => {
  it("never runs more than the limit at once and keeps the input order", async () => {
    let running = 0;
    let peak = 0;
    const finished: string[] = [];
    // A fake run: the commands finish in the reverse order of their delays.
    const run = async (command: string): Promise<Result> => {
      running++;
      peak = Math.max(peak, running);
      await new Promise((resolve) => setTimeout(resolve, Number(command)));
      running--;
      finished.push(command);
      return { command, code: 0, timedOut: false, durationMs: Number(command), output: "" };
    };

    const results = await runAll(["60", "10", "40", "20", "30"], { concurrency: 2, run });

    expect(peak).toBe(2);
    expect(results.map((result) => result.command)).toEqual(["60", "10", "40", "20", "30"]);
    expect(finished).not.toEqual(["60", "10", "40", "20", "30"]);
  });

  it("calls onDone as each command finishes", async () => {
    const done: string[] = [];
    const run = async (command: string): Promise<Result> => ({ command, code: 1, timedOut: false, durationMs: 1, output: "" });
    await runAll(["a", "b"], { concurrency: 4, run, onDone: (result) => done.push(result.command) });
    expect(done.sort()).toEqual(["a", "b"]);
  });
});

describe("main", () => {
  let output: string[];
  let errors: string[];

  beforeEach(() => {
    output = [];
    errors = [];
    vi.spyOn(console, "log").mockImplementation((line: string) => output.push(line));
    vi.spyOn(console, "error").mockImplementation((line: string) => errors.push(line));
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it("returns 0 and prints a summary when every command succeeds", async () => {
    const code = await main(["--concurrency", "2", node("console.log('one')"), node("console.log('two')")]);
    expect(code).toBe(0);
    expect(output.join("\n")).toContain("one");
    expect(output.at(-1)).toBe("2 commands: 2 passed, 0 failed");
  });

  it("returns 1 and lists the failing command in the summary", async () => {
    const failing = node("process.exit(5)");
    const code = await main([node("process.exit(0)"), failing]);
    expect(code).toBe(1);
    expect(output.some((line) => line.startsWith("   5 ") && line.endsWith(failing))).toBe(true);
    expect(output.at(-1)).toBe("2 commands: 1 passed, 1 failed");
  });

  it("returns 2 for a bad concurrency, a bad timeout, an unknown option or no commands", async () => {
    expect(await main(["--concurrency", "0", "echo a"])).toBe(2);
    expect(await main(["--timeout", "abc", "echo a"])).toBe(2);
    expect(await main(["--nope", "echo a"])).toBe(2);
    expect(await main([])).toBe(2);
    expect(errors.at(-1)).toContain("Usage:");
  });
});
