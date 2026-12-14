// Automatic sign-out after 30 minutes without activity.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import { IDLE_LIMIT_MS, isIdleExpired, parseActivity } from "../lib/idle.ts";

const now = Date.UTC(2026, 11, 6, 10, 0, 0);
const minutes = (m) => m * 60 * 1000;

test("the limit is 30 minutes", () => {
  assert.equal(IDLE_LIMIT_MS, minutes(30));
});

test("recent activity keeps the admin signed in", () => {
  assert.equal(isIdleExpired(now - minutes(1), now), false);
  assert.equal(isIdleExpired(now - minutes(29), now), false);
});

test("30 minutes or more without activity signs out", () => {
  assert.equal(isIdleExpired(now - minutes(30), now), true);
  assert.equal(isIdleExpired(now - minutes(60 * 24), now), true);
});

test("an unknown last activity never signs out (first visit)", () => {
  assert.equal(isIdleExpired(null, now), false);
});

test("a time in the future (clock changed) counts as recent", () => {
  assert.equal(isIdleExpired(now + minutes(90), now), false);
});

test("stored values are read safely", () => {
  assert.equal(parseActivity(String(now)), now);
  assert.equal(parseActivity(null), null);
  assert.equal(parseActivity(undefined), null);
  assert.equal(parseActivity(""), null);
  assert.equal(parseActivity("abc"), null);
  assert.equal(parseActivity("-5"), null);
  assert.equal(parseActivity("0"), null);
});

test("a custom limit is respected", () => {
  assert.equal(isIdleExpired(now - minutes(5), now, minutes(5)), true);
  assert.equal(isIdleExpired(now - minutes(4), now, minutes(5)), false);
});
