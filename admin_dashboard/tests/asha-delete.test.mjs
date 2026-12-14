// Deleting ASHA worker accounts: only workers without any records.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import { deletionBlockers } from "../lib/asha-delete.ts";

const none = { babies: 0, screenings: 0, referrals: 0, visits: 0 };

test("a worker with no records can be deleted", () => {
  assert.deepEqual(deletionBlockers(none), []);
});

test("any baby, screening, referral or visit blocks deletion", () => {
  for (const key of Object.keys(none)) {
    assert.equal(deletionBlockers({ ...none, [key]: 1 }).length, 1, key);
  }
});

test("the reasons are counted in plain words", () => {
  assert.deepEqual(deletionBlockers({ babies: 1, screenings: 3, referrals: 0, visits: 2 }), [
    "1 baby registered",
    "3 screenings done",
    "2 home visits",
  ]);
});

test("babies assigned to the worker also block deletion", () => {
  assert.deepEqual(deletionBlockers({ babies: 0, screenings: 0, referrals: 0, visits: 0, assigned: 2 }), ["2 babies assigned"]);
});
