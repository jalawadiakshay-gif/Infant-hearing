// Read-only dashboard viewers (doctors, district officials).
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import {
  districtChoices,
  inDistrict,
  isAdminOnlyPath,
  parseViewerBody,
  scopeToDistrict,
  staffFromClaims,
} from "../lib/staff.ts";

test("role from the account's claims", () => {
  assert.deepEqual(staffFromClaims({ admin: true }, false), { role: "admin", district: null });
  assert.deepEqual(staffFromClaims({}, true), { role: "admin", district: null }); // ADMIN_EMAILS
  // An administrator is never limited, even with a leftover district claim.
  assert.deepEqual(staffFromClaims({ admin: true, viewer: true, district: "Pune" }, false), { role: "admin", district: null });
  assert.deepEqual(staffFromClaims({ viewer: true }, false), { role: "viewer", district: null });
  assert.deepEqual(staffFromClaims({ viewer: true, district: " Belagavi " }, false), { role: "viewer", district: "Belagavi" });
  assert.deepEqual(staffFromClaims({ viewer: true, district: "  " }, false), { role: "viewer", district: null });
  // Parents, ASHA workers and claims that are not exactly true: no access.
  assert.equal(staffFromClaims({}, false), null);
  assert.equal(staffFromClaims({ viewer: "true", admin: 1 }, false), null);
});

test("administrators' pages", () => {
  for (const p of ["/account-deletion", "/activity", "/app-updates", "/dashboard-users", "/activity/x"]) {
    assert.equal(isAdminOnlyPath(p), true, p);
  }
  for (const p of ["/", "/children", "/children/abc", "/screenings", "/referrals", "/followups", "/asha-workers", "/reports", "/activityx"]) {
    assert.equal(isAdminOnlyPath(p), false, p);
  }
});

test("district limit: same name in any case, nothing without a district", () => {
  assert.equal(inDistrict("Belagavi", null), true);
  assert.equal(inDistrict(null, null), true);
  assert.equal(inDistrict(" belagavi ", "Belagavi"), true);
  assert.equal(inDistrict("Pune", "Belagavi"), false);
  assert.equal(inDistrict(null, "Belagavi"), false);
  assert.equal(inDistrict("", "Belagavi"), false);
});

const data = {
  users: "kept as it is",
  ashas: [
    { uid: "a1", district: "Belagavi" },
    { uid: "a2", district: "Pune" },
    { uid: "a3" },
  ],
  children: [
    { childId: "c1", district: "Belagavi" },
    { childId: "c2", district: "Pune" },
    { childId: "c3", district: null }, // family baby without an ASHA worker
  ],
  screenings: [{ childId: "c1" }, { childId: "c2" }, { childId: "c3" }],
  referrals: [{ childId: "c2" }, { childId: "c1" }],
  followups: [{ childId: "c3" }, { childId: "c1" }],
};

test("a district viewer gets only that district's babies and records", () => {
  const scoped = scopeToDistrict(data, "belagavi");
  assert.deepEqual(scoped.ashas.map((a) => a.uid), ["a1"]);
  assert.deepEqual(scoped.children.map((c) => c.childId), ["c1"]);
  assert.deepEqual(scoped.screenings, [{ childId: "c1" }]);
  assert.deepEqual(scoped.referrals, [{ childId: "c1" }]);
  assert.deepEqual(scoped.followups, [{ childId: "c1" }]);
  assert.equal(scoped.users, "kept as it is");
  // No limit: everything, unchanged.
  assert.equal(scopeToDistrict(data, null), data);
});

test("districts to choose from", () => {
  assert.deepEqual(
    districtChoices([{ district: "Pune" }, { district: " belagavi" }, { district: "Belagavi" }, { district: null }, {}, { district: " " }]),
    ["belagavi", "Pune"],
  );
});

test("the Add a viewer form", () => {
  assert.deepEqual(parseViewerBody({ email: " Dr.Meera@Example.ORG ", name: " Dr.  Meera ", title: "", district: "Belagavi" }), {
    viewer: { email: "dr.meera@example.org", name: "Dr. Meera", title: null, district: "Belagavi" },
  });
  assert.deepEqual(parseViewerBody({ email: "a@b.in", name: "Officer", district: "" }), {
    viewer: { email: "a@b.in", name: "Officer", title: null, district: null },
  });
  assert.ok("error" in parseViewerBody({ email: "not-an-email", name: "X Y" }));
  assert.ok("error" in parseViewerBody({ email: "asha1023@asha.baalshravya.app", name: "Sunita" }));
  assert.ok("error" in parseViewerBody({ email: "a@b.in", name: "X" }));
  assert.ok("error" in parseViewerBody({ email: "a@b.in", name: "Officer", title: "x".repeat(81) }));
  assert.ok("error" in parseViewerBody(null));
});
