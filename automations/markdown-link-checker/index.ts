import { access, readdir, readFile, stat } from "node:fs/promises";
import { dirname, join, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const USAGE = "Usage: index.ts [PATH...]   (files or folders, default: current folder)";
const SKIPPED_FOLDERS = new Set(["node_modules", ".git"]);

export type Link = { line: number; target: string };
type BrokenLink = Link & { file: string };

// [text](target), ![alt](target), [text](<target with spaces>), with an optional "title".
const LINK = /!?\[[^\]]*\]\(\s*(?:<([^>]+)>|([^)\s]+))(?:\s+"[^"]*")?\s*\)/g;
// http:, https:, mailto:, ftp: ... and protocol-relative //host links are not files.
const EXTERNAL = /^([a-z][a-z0-9+.-]*:|\/\/)/i;

export function findLinks(markdown: string): Link[] {
  const links: Link[] = [];
  let inFence = false;
  markdown.split(/\r?\n/).forEach((text, index) => {
    if (/^\s*(```|~~~)/.test(text)) {
      inFence = !inFence;
      return;
    }
    if (inFence) return;
    const withoutCode = text.replace(/`[^`]*`/g, "");
    for (const match of withoutCode.matchAll(LINK)) {
      const target = match[1] ?? match[2];
      if (target) links.push({ line: index + 1, target });
    }
  });
  return links;
}

/** The file a link points to, or undefined when the link is not a local file. */
function localPath(file: string, target: string): string | undefined {
  if (EXTERNAL.test(target)) return undefined;
  const path = target.split(/[?#]/)[0] ?? "";
  if (path === "") return undefined; // "#section" points inside the same file.
  let decoded = path;
  try {
    decoded = decodeURIComponent(path);
  } catch {
    // A stray % is not an encoding: keep the name as written.
  }
  // "/docs/a.md" starts at the folder the check runs from, as on GitHub at the repository root.
  return decoded.startsWith("/") ? join(process.cwd(), decoded) : resolve(dirname(file), decoded);
}

async function exists(path: string): Promise<boolean> {
  try {
    await access(path);
    return true;
  } catch {
    return false;
  }
}

async function markdownFiles(path: string): Promise<string[]> {
  const info = await stat(path).catch(() => {
    throw new Error(`Cannot read ${path}`);
  });
  if (!info.isDirectory()) return [path];
  const entries = await readdir(path, { recursive: true });
  return entries
    .filter((entry) => entry.toLowerCase().endsWith(".md"))
    .filter((entry) => !entry.split(sep).some((part) => SKIPPED_FOLDERS.has(part)))
    .sort()
    .map((entry) => join(path, entry));
}

async function checkFile(file: string): Promise<{ checked: number; broken: BrokenLink[] }> {
  const links = findLinks(await readFile(file, "utf8")).flatMap((link) => {
    const path = localPath(file, link.target);
    return path === undefined ? [] : [{ ...link, path }];
  });
  // Every link of the file is checked at the same time.
  const found = await Promise.all(links.map((link) => exists(link.path)));
  const broken = links
    .filter((_, index) => !found[index])
    .map(({ line, target }) => ({ file, line, target }));
  return { checked: links.length, broken };
}

export async function main(args: string[]): Promise<number> {
  try {
    const { positionals } = parseArgs({ args, options: {}, allowPositionals: true });
    const paths = positionals.length > 0 ? positionals : ["."];
    const files = (await Promise.all(paths.map(markdownFiles))).flat();
    if (files.length === 0) throw new Error(`No Markdown files in ${paths.join(", ")}`);

    // Promise.all keeps the order of the files, so the report is stable.
    const results = await Promise.all(files.map(checkFile));
    const checked = results.reduce((total, result) => total + result.checked, 0);
    const broken = results.flatMap((result) => result.broken);

    for (const link of broken) console.log(`${link.file}:${link.line}  ${link.target}`);
    if (broken.length > 0) {
      const brokenFiles = new Set(broken.map((link) => link.file)).size;
      console.log(
        `${broken.length} broken links in ${brokenFiles} files (${checked} relative links checked)`,
      );
      return 1;
    }
    console.log(`OK: ${files.length} files, ${checked} relative links checked`);
    return 0;
  } catch (error) {
    console.error(`${error instanceof Error ? error.message : String(error)}\n${USAGE}`);
    return 2;
  }
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2));
}
