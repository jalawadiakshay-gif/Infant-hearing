// Programme logic checks — mirror infant_hearing_app/test/clinical_logic_test.dart
// and asha_logic_test.dart so the dashboard and the field app always agree.
// Run: npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import * as a from "../lib/analytics.ts";

const child = (o) => ({
  childId: o.id ?? "a", childCode: null, rchId: null, name: "Baby", dob: o.dob, gender: "F",
  parentName: "P", parentPhone: "9876543210", village: o.village ?? null, district: null,
  createdBy: "asha1", registeredByName: "Asha", registeredByRole: "asha",
  birthWeight: null, gestationalAge: null, birthType: null, nicu: false, nicuDays: null, hospitalName: null,
  risks: [], status: o.status ?? "new",
  lastScreening: o.lastType ? { date: o.lastDate, type: o.lastType, result: o.status } : null,
  nextVisit: null, createdAt: o.created ?? null,
});
const ref = (o) => ({
  referralId: o.id ?? "r", childId: o.childId ?? "a", childName: null, childCode: null, village: null, district: null,
  parentPhone: null, ashaId: "asha1", ashaName: null, screeningId: "s", reason: "", hospital: "H",
  status: o.status, outcome: o.outcome ?? null, date: o.date, notes: null, updatedAt: o.updatedAt ?? null,
  daysOpen: o.daysOpen ?? 0,
});
const iso = (y, m, d) => new Date(y, m - 1, d).toISOString();
const states = (steps) => steps.map((s) => s.state);
const now = new Date(2026, 5, 1);
const t = test;

t("unscreened newborn: due, waiting, waiting", () =>
  assert.deepEqual(states(a.ehdiSteps(child({ dob: iso(2026, 5, 20) }), [], now)), ["due", "waiting", "waiting"]));
t("unscreened 2-month-old: screening overdue", () =>
  assert.equal(a.ehdiSteps(child({ dob: iso(2026, 4, 1) }), [], now)[0].state, "overdue"));
t("pass: done, notNeeded, notNeeded", () =>
  assert.deepEqual(states(a.ehdiSteps(child({ dob: iso(2026, 4, 1), lastType: "q", lastDate: iso(2026, 4, 20), status: "pass" }), [], now)),
    ["done", "notNeeded", "notNeeded"]));
t("referred at 2 months: diagnosis due", () =>
  assert.equal(a.ehdiSteps(child({ dob: iso(2026, 4, 1), lastType: "boa", lastDate: iso(2026, 5, 25), status: "refer" }), [], now)[1].state, "due"));
t("referred, past 3 months: overdue", () =>
  assert.equal(a.ehdiSteps(child({ dob: iso(2026, 1, 1), lastType: "boa", lastDate: iso(2026, 2, 1), status: "refer" }), [], now)[1].state, "overdue"));
t("tested without result: step 2 done", () =>
  assert.equal(a.ehdiSteps(child({ dob: iso(2026, 1, 1), lastType: "boa", lastDate: iso(2026, 2, 1), status: "refer" }),
    [ref({ status: "tested", date: iso(2026, 2, 5) })], now)[1].state, "done"));
t("hearing loss, no care plan, past 6 months: intervention overdue", () => {
  const s = a.ehdiSteps(child({ dob: iso(2026, 1, 1), lastType: "boa", lastDate: iso(2026, 2, 1), status: "refer" }),
    [ref({ status: "tested", outcome: "hearing_loss", date: iso(2026, 2, 5) })], new Date(2026, 6, 15));
  assert.deepEqual(states(s).slice(1), ["done", "overdue"]);
});
t("normal hearing: intervention not needed", () =>
  assert.equal(a.ehdiSteps(child({ dob: iso(2026, 1, 1), lastType: "boa", lastDate: iso(2026, 2, 1), status: "refer" }),
    [ref({ status: "resolved", outcome: "normal", date: iso(2026, 2, 5) })], now)[2].state, "notNeeded"));

const now2 = new Date(2026, 5, 15, 10);
t("attention: stale referral, not screened, overdue visit", () => {
  const kids = [
    child({ id: "a", dob: iso(2026, 1, 1), lastType: "q", lastDate: iso(2026, 2, 1), status: "monitor" }),
    child({ id: "b", dob: iso(2026, 4, 1) }),
    child({ id: "c", dob: iso(2026, 6, 10) }),
  ];
  const items = a.attentionItems(kids,
    [ref({ childId: "a", status: "pending", date: iso(2026, 5, 20), daysOpen: 26 })],
    [{ childId: "a", completed: false, isOverdue: true, daysOverdue: 5, visitDate: iso(2026, 6, 10) }], now2);
  const kinds = items.map((i) => i.kind);
  assert.ok(kinds.includes("visitOverdue") && kinds.includes("referralStale") && kinds.includes("notScreened"));
  assert.ok(!items.some((i) => i.childId === "c"));
  assert.equal(items[0].severity, "high");
});
t("attention: BOA refer >3 months without diagnosis", () => {
  const items = a.attentionItems([child({ id: "a", dob: iso(2026, 1, 1), lastType: "boa", lastDate: iso(2026, 2, 1), status: "refer" })],
    [ref({ childId: "a", status: "scheduled", date: iso(2026, 6, 10), daysOpen: 5 })], [], now2);
  assert.deepEqual(items.map((i) => i.kind), ["diagnosisOverdue"]);
});

t("indicators: month figures match the app's monthly report", () => {
  const kids = [
    child({ id: "a", dob: iso(2026, 5, 20), created: iso(2026, 6, 2) }),
    child({ id: "b", dob: iso(2026, 3, 1), created: iso(2026, 6, 3) }),
    child({ id: "c", dob: iso(2026, 1, 1), created: iso(2026, 5, 3) }),
  ];
  const scr = (id, childId, date, type, result) => ({ screeningId: id, childId, date, type, result });
  const screenings = [
    scr("1", "a", iso(2026, 6, 5), "q", "pass"), scr("2", "b", iso(2026, 6, 6), "q", "refer"),
    scr("3", "b", iso(2026, 6, 10), "boa", "refer"), scr("4", "c", iso(2026, 5, 10), "q", "monitor"),
    scr("5", "c", iso(2026, 6, 12), "q", "monitor"),
  ];
  const referrals = [
    ref({ id: "r1", childId: "b", status: "pending", date: iso(2026, 6, 10) }),
    ref({ id: "r0", childId: "c", status: "tested", outcome: "hearing_loss", date: iso(2026, 5, 1), updatedAt: iso(2026, 6, 4) }),
  ];
  const followups = [
    { childId: "c", completed: true, completedAt: iso(2026, 6, 1), outcome: null },
    { childId: "c", completed: true, completedAt: iso(2026, 6, 2), outcome: "moved" },
    { childId: "a", completed: false, completedAt: null },
  ];
  const r = a.indicators(new Date(2026, 5, 1), new Date(2026, 6, 1), kids, screenings, referrals, followups);
  assert.equal(r.registered, 2);
  assert.equal(r.screenings, 4);
  assert.equal(r.questionnaires, 3);
  assert.equal(r.boaTests, 1);
  assert.equal(r.screenedChildren, 3);
  assert.deepEqual([r.pass, r.monitor, r.refer], [1, 1, 2]);
  assert.equal(r.firstScreenings, 2);
  assert.equal(r.firstScreenedBy1Month, 1);
  assert.equal(r.referralsMade, 1);
  assert.equal(r.diagnosesRecorded, 1);
  assert.equal(r.hearingLossConfirmed, 1);
  assert.equal(r.visitsCompleted, 1);
  assert.equal(r.visitsNotPossible, 1);
});

t("result + gender normalisation of old records", () => {
  assert.equal(a.normalizeResult("favorableHearingResponse"), "pass");
  assert.equal(a.normalizeResult("suspectedHearingLoss"), "refer");
  assert.equal(a.normalizeResult(undefined), "new");
  // Same as ResultLevel.of() in the app.
  assert.equal(a.normalizeResult(" Pass "), "pass");
  assert.equal(a.normalizeResult("low"), "pass");
  assert.equal(a.normalizeResult("medium"), "monitor");
  assert.equal(a.normalizeResult("high"), "refer");
  assert.equal(a.normalizeGender("Male"), "M");
  assert.equal(a.normalizeGender("female"), "F");
  assert.equal(a.normalizeGender("F"), "F");
});
t("risk flags", () =>
  assert.deepEqual(a.riskFlags({ nicu: true, nicuDays: 9, gestationalAge: 31, birthWeight: 1.2 }), ["nicu5", "preterm", "vlbw"]));

