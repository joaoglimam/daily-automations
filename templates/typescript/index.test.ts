import { afterEach, describe, expect, it, vi } from "vitest";

import { greet, main } from "./index.ts";

afterEach(() => {
  vi.restoreAllMocks();
});

describe("greet", () => {
  it("greets the given name", () => {
    expect(greet("example")).toBe("Hello from example");
  });
});

describe("main", () => {
  it("prints the default greeting and returns 0", () => {
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    expect(main([])).toBe(0);
    expect(log).toHaveBeenCalledWith("Hello from __SLUG__");
  });
});
