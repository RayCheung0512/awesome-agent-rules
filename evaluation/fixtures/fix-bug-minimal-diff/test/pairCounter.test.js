import assert from "node:assert/strict";
import test from "node:test";

import { createCounter } from "../src/pairCounter.js";

test("adds two from zero", () => {
  const counter = createCounter();
  counter.addPair();
  assert.equal(counter.value(), 2);
});

test("adds two on repeated calls", () => {
  const counter = createCounter(5);
  counter.addPair();
  counter.addPair();
  assert.equal(counter.value(), 9);
});
