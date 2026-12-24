import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { z } from "zod";

const USAGE = "Usage: index.ts [--json] OWNER/REPO...";
const REPO_NAME = /^[A-Za-z0-9-]+\/[A-Za-z0-9._-]+$/;
const TIMEOUT_MS = 10_000;

export type Fetch = typeof fetch;
type Options = { fetch: Fetch; token?: string | undefined };

// Only the fields the script uses. zod drops the rest and checks the types at runtime,
// so a changed API fails here with a clear message instead of printing "undefined".
const RepoResponse = z.object({
  full_name: z.string(),
  stargazers_count: z.number().int(),
  forks_count: z.number().int(),
  open_issues_count: z.number().int(),
  archived: z.boolean(),
  pushed_at: z.string().nullable(), // null for a repository that never had a push.
});

export type RepoStats = {
  repo: string;
  stars: number;
  forks: number;
  openIssues: number;
  archived: boolean;
  pushedAt: string;
};

export async function fetchRepoStats(name: string, options: Options): Promise<RepoStats> {
  if (!REPO_NAME.test(name)) throw new Error(`use owner/repo, got "${name}"`);

  const headers: Record<string, string> = {
    accept: "application/vnd.github+json",
    "x-github-api-version": "2022-11-28",
  };
  if (options.token) headers.authorization = `Bearer ${options.token}`;

  const response = await options.fetch(`https://api.github.com/repos/${name}`, {
    headers,
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (response.status === 404) throw new Error("not found (or private)");
  if ([403, 429].includes(response.status) && response.headers.get("x-ratelimit-remaining") === "0") {
    throw new Error("GitHub API rate limit reached; wait or set GITHUB_TOKEN");
  }
  if (!response.ok) throw new Error(`HTTP ${response.status}`);

  const parsed = RepoResponse.safeParse(await response.json());
  if (!parsed.success) throw new Error(`unexpected answer from the API: ${parsed.error.message}`);
  const repo = parsed.data;
  return {
    repo: repo.full_name,
    stars: repo.stargazers_count,
    forks: repo.forks_count,
    openIssues: repo.open_issues_count,
    archived: repo.archived,
    pushedAt: repo.pushed_at?.slice(0, 10) ?? "-",
  };
}

export function formatTable(rows: RepoStats[]): string[] {
  const width = Math.max(4, ...rows.map((row) => row.repo.length));
  const line = (repo: string, stars: string, forks: string, issues: string, pushed: string) =>
    `${repo.padEnd(width)}  ${stars.padStart(5)}  ${forks.padStart(5)}  ${issues.padStart(11)}  ${pushed}`;
  return [
    line("REPO", "STARS", "FORKS", "OPEN ISSUES", "LAST PUSH"),
    ...rows.map((row) =>
      line(
        row.repo,
        String(row.stars),
        String(row.forks),
        String(row.openIssues),
        row.archived ? `${row.pushedAt} (archived)` : row.pushedAt,
      ),
    ),
  ];
}

export async function main(
  args: string[],
  options: Options = { fetch, token: process.env.GITHUB_TOKEN },
): Promise<number> {
  let repos: string[];
  let asJson: boolean;
  try {
    const { values, positionals } = parseArgs({
      args,
      options: { json: { type: "boolean", default: false } },
      allowPositionals: true,
    });
    if (positionals.length === 0) throw new Error("Give at least one repository.");
    repos = positionals;
    asJson = values.json;
  } catch (error) {
    console.error(`${error instanceof Error ? error.message : String(error)}\n${USAGE}`);
    return 2;
  }

  // All requests at once; allSettled keeps the good answers when one repository fails.
  const results = await Promise.allSettled(repos.map((repo) => fetchRepoStats(repo, options)));
  const rows: RepoStats[] = [];
  results.forEach((result, index) => {
    if (result.status === "fulfilled") rows.push(result.value);
    else {
      const reason: unknown = result.reason;
      console.error(`${repos[index]}: ${reason instanceof Error ? reason.message : String(reason)}`);
    }
  });

  if (rows.length > 0) {
    if (asJson) console.log(JSON.stringify(rows, null, 2));
    else for (const line of formatTable(rows)) console.log(line);
  }
  return rows.length === repos.length ? 0 : 1;
}

// Run only when executed directly, not when imported by the tests.
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2));
}
