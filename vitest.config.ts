import { defineConfig } from "vitest/config";

const sampleRoot = process.env.SAMPLE_ROOT;

export default defineConfig({
  test: {
    include: [
      "automations/**/*.test.ts",
      ...(sampleRoot ? [`${sampleRoot}/**/*.test.ts`] : []),
    ],
    passWithNoTests: true,
  },
});
