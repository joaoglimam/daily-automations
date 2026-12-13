import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

export function greet(name: string): string {
  return `Hello from ${name}`;
}

export function main(args: string[]): number {
  console.log(greet(args[0] ?? "__SLUG__"));
  return 0;
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
