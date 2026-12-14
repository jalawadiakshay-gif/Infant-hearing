// Assigning family-registered babies to ASHA workers.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import {
  MAX_ASSIGN_ITEMS,
  needsAsha,
  newOwnerOfOpenWork,
  parseAssignBody,
  placeKey,
  planVillageMatches,
  previousCarer,
  suggestAshas,
  visitWorkerUid,
} from "../lib/asha-assign.ts";

const worker = (uid, village, extra = {}) => ({
  uid,
  name: `Worker ${uid}`,
  ashaId: `ASHA-${uid}`,
  village,
  district: "Dharwad",
  disabled: false,
  ...extra,
});
const baby = (childId, village, extra = {}) => ({
  childId,
  village,
  district: null,
  createdBy: "parent1",
  registeredByRole: "parent",
  assignedAsha: null,
  ...extra,
});

test("village names match without case, spaces or punctuation", () => {
  assert.equal(placeKey("  Kalghatgi. "), "kalghatgi");
  assert.equal(placeKey("Hubli-Dharwad"), placeKey("hubli dharwad"));
  assert.equal(placeKey("ಧಾರವಾಡ"), "ಧಾರವಾಡ");
  assert.equal(placeKey(null), "");
});

test("a family baby without a worker needs one; an ASHA-registered or assigned baby does not", () => {
  assert.equal(needsAsha(baby("c1", "A")), true);
  assert.equal(needsAsha(baby("c1", "A", { registeredByRole: null })), true, "unknown registrant counts as family");
  assert.equal(needsAsha(baby("c1", "A", { assignedAsha: { uid: "w1" } })), false);
  assert.equal(needsAsha(baby("c1", "A", { assignedAsha: { uid: "w1", disabled: true } })), true, "disabled worker");
  assert.equal(needsAsha(baby("c1", "A", { registeredByRole: "asha", createdBy: "w1" })), false);
});

test("suggestions: same village first, then same district, never disabled workers or the registrant", () => {
  const ashas = [
    worker("w1", "Other", { name: "Anita" }),
    worker("w2", "kalghatgi", { name: "Zarina" }),
    worker("w3", "Kalghatgi", { name: "Bhavana", disabled: true }),
    worker("w4", "Elsewhere", { name: "Chitra", district: "Belagavi" }),
    worker("w5", "Kalghatgi", { name: "Deepa" }),
  ];
  const ranked = suggestAshas(baby("c1", "Kalghatgi", { district: "Belagavi", createdBy: "w5", registeredByRole: "asha" }), ashas);
  assert.deepEqual(
    ranked.map((r) => [r.asha.uid, r.match]),
    [
      ["w2", "village"],
      ["w4", "district"],
      ["w1", null],
    ],
  );
});

test("village plan: one worker matches, none or several are listed for a manual choice", () => {
  const ashas = [worker("w1", "Alnavar"), worker("w2", "Dhumwad"), worker("w3", "Dhumwad"), worker("w4", "Kundgol", { disabled: true })];
  const plan = planVillageMatches(
    [
      baby("c1", " alnavar"),
      baby("c2", "Dhumwad"),
      baby("c3", "Kundgol"),
      baby("c4", null),
      baby("c5", "Alnavar", { assignedAsha: { uid: "w9" } }),
      baby("c6", "Alnavar", { registeredByRole: "asha", createdBy: "w1" }),
    ],
    ashas,
  );
  assert.deepEqual(plan.matches, [{ childId: "c1", ashaUid: "w1" }]);
  assert.deepEqual(plan.several, ["c2"]);
  assert.deepEqual(plan.noWorker, ["c3", "c4"], "disabled worker and no village");
});

test("visits count for whoever closed them, otherwise for their owner", () => {
  assert.equal(visitWorkerUid({ ashaId: "parent1", completed: true, completedBy: "w1" }), "w1");
  assert.equal(visitWorkerUid({ ashaId: "w1", completed: true, completedBy: null }), "w1");
  assert.equal(visitWorkerUid({ ashaId: "w1", completed: false, completedBy: null }), "w1");
});

test("open work follows the new worker, or goes back to the registrant", () => {
  assert.equal(newOwnerOfOpenWork("parent1", "w2"), "w2");
  assert.equal(newOwnerOfOpenWork("parent1", null), "parent1");
});

test("whose open work moves: the assigned worker, else the ASHA worker who registered the baby", () => {
  // Moved again: the assigned worker's visits and referrals go with the baby.
  assert.equal(previousCarer("w1", "asha0", "asha"), "w1");
  assert.equal(previousCarer("w1", "parent1", "parent"), "w1");
  // First moved away from the worker who registered it: hers move too, so
  // her reminders (app and WhatsApp) stop and the new worker's start.
  assert.equal(previousCarer(null, "asha0", "asha"), "asha0");
  // Registered by the family, nobody assigned yet: the family's records stay.
  assert.equal(previousCarer(null, "parent1", "parent"), null);
  assert.equal(previousCarer(null, "parent1", null), null);
  assert.equal(previousCarer(null, "", "asha"), null);
});

test("assign request body is validated", () => {
  assert.deepEqual(parseAssignBody({ items: [{ childId: "c1", ashaUid: "w1" }, { childId: "c2", ashaUid: null }] }), {
    items: [
      { childId: "c1", ashaUid: "w1" },
      { childId: "c2", ashaUid: null },
    ],
  });
  assert.deepEqual(parseAssignBody({ items: [{ childId: "c1", ashaUid: "" }] }), { items: [{ childId: "c1", ashaUid: null }] });
  for (const bad of [
    null,
    {},
    { items: [] },
    { items: [{ childId: "", ashaUid: "w1" }] },
    { items: [{ childId: "c/1", ashaUid: "w1" }] },
    { items: [{ childId: "c1", ashaUid: "w 1" }] },
    { items: [{ childId: "c1", ashaUid: 5 }] },
    { items: [{ childId: "c1", ashaUid: "w1" }, { childId: "c1", ashaUid: "w2" }] },
    { items: Array.from({ length: MAX_ASSIGN_ITEMS + 1 }, (_, i) => ({ childId: `c${i}`, ashaUid: "w1" })) },
  ]) {
    assert.ok("error" in parseAssignBody(bad), JSON.stringify(bad)?.slice(0, 80));
  }
});
