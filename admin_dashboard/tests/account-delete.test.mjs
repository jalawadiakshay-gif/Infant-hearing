// Deleting a parent's account removes exactly that parent's records.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import {
  CONFIRM_WORD,
  chunks,
  isDeletableRole,
  isDeletionReason,
  planAccountDeletion,
} from "../lib/account-delete.ts";

const records = {
  children: [
    { id: "c1", createdBy: "parentA" },
    { id: "c2", createdBy: "parentA" },
    { id: "c3", createdBy: "parentB" },
    { id: "c4", createdBy: "asha1" },
  ],
  screenings: [
    { id: "s1", childId: "c1", conductedBy: "parentA" },
    { id: "s2", childId: "c2", conductedBy: "parentA" },
    { id: "s3", childId: "c3", conductedBy: "parentB" },
    { id: "s4", childId: "c4", conductedBy: "asha1" },
    { id: "s5", childId: "gone", conductedBy: "parentA" }, // baby record already removed
    { id: "s6", childId: null, conductedBy: "parentB" },
  ],
  followups: [
    { id: "f1", childId: "c1", ashaId: "parentA" },
    { id: "f2", childId: "c3", ashaId: "parentB" },
    { id: "f3", childId: "c4", ashaId: "asha1" },
  ],
  referrals: [
    { id: "r1", childId: "c2", ashaId: "parentA" },
    { id: "r2", childId: "c4", ashaId: "asha1" },
  ],
};

test("all of the parent's babies and their records are included", () => {
  assert.deepEqual(planAccountDeletion("parentA", records), {
    childIds: ["c1", "c2"],
    screeningIds: ["s1", "s2", "s5"],
    followupIds: ["f1"],
    referralIds: ["r1"],
  });
});

test("nobody else's records are ever included", () => {
  const plan = planAccountDeletion("parentA", records);
  const all = [...plan.childIds, ...plan.screeningIds, ...plan.followupIds, ...plan.referralIds];
  for (const id of ["c3", "c4", "s3", "s4", "s6", "f2", "f3", "r2"]) assert.ok(!all.includes(id), id);
});

test("an account without records deletes nothing else", () => {
  assert.deepEqual(planAccountDeletion("parentC", records), {
    childIds: [],
    screeningIds: [],
    followupIds: [],
    referralIds: [],
  });
});

test("a record listed twice is deleted once", () => {
  const twice = { ...records, screenings: [...records.screenings, records.screenings[0]] };
  assert.deepEqual(planAccountDeletion("parentA", twice).screeningIds, ["s1", "s2", "s5"]);
});

test("only parent accounts can be deleted here", () => {
  assert.equal(isDeletableRole("parent"), true);
  assert.equal(isDeletableRole(undefined), true);
  assert.equal(isDeletableRole(null), true);
  for (const role of ["asha", "admin", "clinician"]) assert.equal(isDeletableRole(role), false, role);
});

test("the reason must be one of the listed ones", () => {
  assert.equal(isDeletionReason("app_request"), true);
  assert.equal(isDeletionReason("contact_request"), true);
  assert.equal(isDeletionReason("other"), true);
  assert.equal(isDeletionReason("toString"), false);
  assert.equal(isDeletionReason(""), false);
  assert.equal(isDeletionReason(undefined), false);
});

test("the confirmation word is DELETE", () => {
  assert.equal(CONFIRM_WORD, "DELETE");
});

test("Firestore `in` queries get at most 30 values", () => {
  const ids = Array.from({ length: 65 }, (_, i) => `id${i}`);
  const parts = chunks(ids);
  assert.deepEqual(parts.map((p) => p.length), [30, 30, 5]);
  assert.deepEqual(parts.flat(), ids);
  assert.deepEqual(chunks([]), []);
});
