import { spawn, type ChildProcess } from "node:child_process";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const USAGE = 'Usage: index.ts [--concurrency N] [--timeout SECONDS] "COMMAND" ["COMMAND"...]';
const TIMEOUT_EXIT_CODE = 124; // The same code as the coreutils `timeout` command.

export type Result = {
  command: string;
  code: number;
  timedOut: boolean;
  durationMs: number;
  output: string;
};

type RunOptions = {
  concurrency: number;
  run?: (command: string) => Promise<Result>;
  onDone?: (result: Result) => void;
};

/** Stop the command and everything it started, not only the shell around it. */
function killTree(child: ChildProcess): void {
  if (child.pid === undefined) return;
  if (process.platform === "win32") {
    spawn("taskkill", ["/pid", String(child.pid), "/T", "/F"], { stdio: "ignore" });
  } else {
    // The child leads its own process group (detached), so -pid reaches the whole group.
    process.kill(-child.pid, "SIGTERM");
  }
}

export function runCommand(command: string, options: { timeoutMs?: number } = {}): Promise<Result> {
  const started = performance.now();
  return new Promise((done) => {
    const child = spawn(command, {
      shell: true,
      detached: process.platform !== "win32",
      stdio: ["ignore", "pipe", "pipe"],
    });
    const chunks: Buffer[] = [];
    child.stdout?.on("data", (chunk: Buffer) => chunks.push(chunk));
    child.stderr?.on("data", (chunk: Buffer) => chunks.push(chunk));

    let timedOut = false;
    const timer =
      options.timeoutMs === undefined
        ? undefined
        : setTimeout(() => {
            timedOut = true;
            killTree(child);
          }, options.timeoutMs);

    const finish = (code: number): void => {
      clearTimeout(timer);
      done({
        command,
        code: timedOut ? TIMEOUT_EXIT_CODE : code,
        timedOut,
        durationMs: Math.max(1, Math.round(performance.now() - started)),
        output: Buffer.concat(chunks).toString("utf8"),
      });
    };
    // "close" waits for the output pipes, so no line is lost. A spawn error never closes them.
    child.on("close", (code) => finish(code ?? 1));
    child.on("error", (error) => {
      chunks.push(Buffer.from(String(error)));
      finish(127);
    });
  });
}

/** Run every command, at most `concurrency` at a time. Results keep the input order. */
export async function runAll(commands: string[], options: RunOptions): Promise<Result[]> {
  const run = options.run ?? ((command: string) => runCommand(command));
  const results: Result[] = new Array<Result>(commands.length);
  let next = 0;

  // Each worker takes the next command until the list is empty. JavaScript runs one
  // callback at a time, so `next++` needs no lock.
  const worker = async (): Promise<void> => {
    while (next < commands.length) {
      const index = next++;
      const result = await run(commands[index] ?? "");
      results[index] = result;
      options.onDone?.(result);
    }
  };
  const workers = Math.min(options.concurrency, commands.length);
  await Promise.all(Array.from({ length: workers }, () => worker()));
  return results;
}

function positiveNumber(text: string | undefined, name: string, fallback: number): number {
  if (text === undefined) return fallback;
  const value = Number(text);
  if (!Number.isFinite(value) || value <= 0) throw new Error(`${name} must be a number above 0.`);
  return value;
}

export async function main(args: string[]): Promise<number> {
  let commands: string[];
  let concurrency: number;
  let timeoutMs: number | undefined;
  try {
    const { values, positionals } = parseArgs({
      args,
      options: { concurrency: { type: "string" }, timeout: { type: "string" } },
      allowPositionals: true,
    });
    concurrency = Math.floor(positiveNumber(values.concurrency, "--concurrency", 4));
    timeoutMs = values.timeout === undefined ? undefined : positiveNumber(values.timeout, "--timeout", 0) * 1000;
    if (concurrency < 1) throw new Error("--concurrency must be 1 or more.");
    if (positionals.length === 0) throw new Error("Give at least one command.");
    commands = positionals;
  } catch (error) {
    console.error(`${error instanceof Error ? error.message : String(error)}\n${USAGE}`);
    return 2;
  }

  // Print each command's output as one block when it finishes, so parallel output never mixes.
  const results = await runAll(commands, {
    concurrency,
    run: (command) => runCommand(command, { timeoutMs }),
    onDone: (result) => {
      const status = result.timedOut ? "TIMEOUT" : result.code === 0 ? "OK" : `FAILED (exit ${result.code})`;
      console.log(`--- ${status} in ${(result.durationMs / 1000).toFixed(1)} s: ${result.command}`);
      if (result.output.trim() !== "") console.log(result.output.trimEnd());
    },
  });

  console.log("");
  console.log("CODE  TIME     COMMAND");
  for (const result of results) {
    const time = `${(result.durationMs / 1000).toFixed(1)} s`;
    console.log(`${String(result.code).padStart(4)}  ${time.padStart(7)}  ${result.command}`);
  }
  const failed = results.filter((result) => result.code !== 0).length;
  console.log(`${results.length} commands: ${results.length - failed} passed, ${failed} failed`);
  return failed === 0 ? 0 : 1;
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2));
}
