import assert from "node:assert/strict";
import { test } from "node:test";
import { total } from "./billing.ts";

test("total", () => {
  assert.equal(total([100, 250]), 350);
  assert.equal(total([]), 0);
});
