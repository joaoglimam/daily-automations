import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { fetchRepoStats, formatTable, main, type Fetch, type RepoStats } from "./index.ts";

// The fields the script reads from GET /repos/{owner}/{repo}, with fake values.
const repoBody = (fullName: string, stars: number) => ({
  full_name: fullName,
  stargazers_count: stars,
  forks_count: 12,
  open_issues_count: 3,
  archived: false,
  pushed_at: "2026-12-20T10:00:00Z",
  extra_field_the_script_ignores: true,
});

const json = (status: number, body: unknown, headers: Record<string, string> = {}): Response =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", ...headers } });

/** A fake fetch that answers by URL and records the requests. */
function fakeFetch(answers: Record<string, Response | Error>): Fetch & { calls: [string, RequestInit | undefined][] } {
  const calls: [string, RequestInit | undefined][] = [];
  const fn = async (url: string | URL | Request, init?: RequestInit): Promise<Response> => {
    calls.push([String(url), init]);
    const answer = answers[String(url)];
    if (answer instanceof Error) throw answer;
    // A body can be read once, so each call gets its own copy.
    return answer?.clone() ?? json(404, { message: "Not Found" });
  };
  return Object.assign(fn, { calls });
}

describe("fetchRepoStats", () => {
  it("returns the typed stats of a repository", async () => {
    const fetch = fakeFetch({ "https://api.github.com/repos/example-org/tools": json(200, repoBody("example-org/tools", 40)) });
    const stats = await fetchRepoStats("example-org/tools", { fetch });
    expect(stats).toEqual({
      repo: "example-org/tools",
      stars: 40,
      forks: 12,
      openIssues: 3,
      archived: false,
      pushedAt: "2026-12-20",
    });
  });

  it("sends the GitHub headers, and the token only when one is given", async () => {
    const fetch = fakeFetch({ "https://api.github.com/repos/a/b": json(200, repoBody("a/b", 1)) });
    await fetchRepoStats("a/b", { fetch });
    await fetchRepoStats("a/b", { fetch, token: "test-only-token" });
    const [first, second] = fetch.calls.map(([, init]) => new Headers(init?.headers));
    expect(first?.get("accept")).toBe("application/vnd.github+json");
    expect(first?.has("authorization")).toBe(false);
    expect(second?.get("authorization")).toBe("Bearer test-only-token");
  });

  it("explains a missing repository and a rate limit", async () => {
    const fetch = fakeFetch({
      "https://api.github.com/repos/a/limited": json(403, { message: "API rate limit exceeded" }, { "x-ratelimit-remaining": "0" }),
    });
    await expect(fetchRepoStats("a/missing", { fetch })).rejects.toThrow("not found");
    await expect(fetchRepoStats("a/limited", { fetch })).rejects.toThrow(/rate limit.*GITHUB_TOKEN/);
  });

  it("rejects an answer that does not have the expected fields", async () => {
    const fetch = fakeFetch({ "https://api.github.com/repos/a/b": json(200, { full_name: "a/b" }) });
    await expect(fetchRepoStats("a/b", { fetch })).rejects.toThrow("unexpected answer");
  });

  it("rejects a name that is not owner/repo before any request", async () => {
    const fetch = fakeFetch({});
    await expect(fetchRepoStats("not-a-repo", { fetch })).rejects.toThrow("owner/repo");
    await expect(fetchRepoStats("a/b/c", { fetch })).rejects.toThrow("owner/repo");
    expect(fetch.calls).toHaveLength(0);
  });
});

describe("formatTable", () => {
  it("aligns the columns and marks archived repositories", () => {
    const rows: RepoStats[] = [
      { repo: "example-org/tools", stars: 1520, forks: 87, openIssues: 14, archived: false, pushedAt: "2026-12-20" },
      { repo: "example-org/old", stars: 3, forks: 0, openIssues: 0, archived: true, pushedAt: "2021-05-01" },
    ];
    expect(formatTable(rows)).toEqual([
      "REPO               STARS  FORKS  OPEN ISSUES  LAST PUSH",
      "example-org/tools   1520     87           14  2026-12-20",
      "example-org/old        3      0            0  2021-05-01 (archived)",
    ]);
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

  const answers = {
    "https://api.github.com/repos/example-org/tools": json(200, repoBody("example-org/tools", 40)),
    "https://api.github.com/repos/example-org/docs": json(200, repoBody("example-org/docs", 9)),
  };

  it("prints a table in the order the repositories were given", async () => {
    expect(await main(["example-org/tools", "example-org/docs"], { fetch: fakeFetch(answers) })).toBe(0);
    expect(output[1]).toMatch(/^example-org\/tools\s+40/);
    expect(output[2]).toMatch(/^example-org\/docs\s+9/);
  });

  it("prints JSON with --json", async () => {
    expect(await main(["--json", "example-org/docs"], { fetch: fakeFetch(answers) })).toBe(0);
    expect(JSON.parse(output.join("\n"))).toEqual([
      { repo: "example-org/docs", stars: 9, forks: 12, openIssues: 3, archived: false, pushedAt: "2026-12-20" },
    ]);
  });

  it("still prints the others and returns 1 when one repository fails", async () => {
    const fetch = fakeFetch({ ...answers, "https://api.github.com/repos/example-org/down": new TypeError("fetch failed") });
    expect(await main(["example-org/tools", "example-org/down", "example-org/gone"], { fetch })).toBe(1);
    expect(output).toHaveLength(2);
    expect(errors).toEqual([
      "example-org/down: fetch failed",
      "example-org/gone: not found (or private)",
    ]);
  });

  it("returns 2 without repositories or with an unknown option", async () => {
    expect(await main([], { fetch: fakeFetch({}) })).toBe(2);
    expect(await main(["--nope", "a/b"], { fetch: fakeFetch({}) })).toBe(2);
  });
});
