// Plain-language helpers and report numbers.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import { reportFileName, reportNumber } from "../lib/report.ts";
import { alertText, nextStep } from "../lib/labels.ts";

test("report number matches the app (screening_report_archive.dart)", () => {
  // Same cases as infant_hearing_app/test/screening_report_archive_test.dart
  assert.equal(reportNumber("q", "a1b2c3d4-0000-4000-8000-000000000001"), "Q-A1B2C3D4");
  assert.equal(reportNumber("boa", "ffeeddcc-1111"), "BOA-FFEEDDCC");
});

test("download file name uses the child ID, test and local date", () => {
  const name = reportFileName({
    type: "q",
    date: new Date(2026, 4, 20, 10, 30).toISOString(),
    childCode: "BSV-MH-2606-ABC123",
    screeningId: "a1b2c3d4-0000",
  });
  assert.equal(name, "Baalshravya_BSV-MH-2606-ABC123_Questionnaire_2026-05-20.pdf");
  assert.equal(
    reportFileName({ type: "boa", date: null, childCode: null, screeningId: "ffeeddcc-1111" }),
    "Baalshravya_BOA-FFEEDDCC_BOA-test.pdf",
  );
});

const child = (o) => ({
  childId: "c",
  status: o.status ?? "new",
  dob: o.dob ?? null,
  nextVisit: o.nextVisit ?? null,
  latestReferral: o.referral ?? null,
});
const today = new Date(2026, 5, 15);

test("next step: hospital result decides before the screening result", () => {
  assert.equal(nextStep(child({ status: "refer" }), today).text, "Hospital hearing test");
  assert.equal(nextStep(child({ status: "refer", referral: { status: "pending", outcome: null } }), today).text, "Fix a hospital appointment");
  assert.equal(nextStep(child({ status: "refer", referral: { status: "tested", outcome: "normal" } }), today).text, "Normal hearing at hospital");
  assert.equal(nextStep(child({ status: "refer", referral: { status: "resolved", outcome: "normal" } }), today).urgent, false);
  assert.equal(nextStep(child({ status: "refer", referral: { status: "resolved", outcome: null } }), today).text, "Referral closed");
  assert.equal(nextStep(child({ status: "refer", referral: { status: "tested", outcome: "repeat" } }), today).text, "Repeat the hospital test");
  const loss = nextStep(child({ status: "refer", referral: { status: "tested", outcome: "hearing_loss" } }), today);
  assert.deepEqual(loss, { text: "Start early support (hearing aids, therapy)", urgent: true });
});

test("next step: a missing hospital appointment outranks an upcoming visit", () => {
  const soon = new Date(2026, 5, 20).toISOString();
  assert.deepEqual(nextStep(child({ status: "refer", nextVisit: soon, referral: { status: "pending", outcome: null } }), today), {
    text: "Fix a hospital appointment",
    urgent: true,
  });
  // Once the appointment is fixed, the planned visit is the next concrete step.
  assert.match(nextStep(child({ status: "refer", nextVisit: soon, referral: { status: "scheduled", outcome: null } }), today).text, /^Home visit on/);
  // A late visit comes first.
  const late = new Date(2026, 5, 1).toISOString();
  assert.match(nextStep(child({ status: "refer", nextVisit: late, referral: { status: "pending", outcome: null } }), today).text, /^Home visit overdue/);
});

test("next step: visits and screening goals", () => {
  const overdue = nextStep(child({ status: "monitor", nextVisit: new Date(2026, 5, 10).toISOString() }), today);
  assert.equal(overdue.urgent, true);
  assert.match(overdue.text, /^Home visit overdue/);
  assert.match(nextStep(child({ status: "monitor", nextVisit: new Date(2026, 5, 20).toISOString() }), today).text, /^Home visit on/);
  assert.equal(nextStep(child({ status: "pass" }), today).text, "No action needed");
  // Born 1 May: the 1-month goal (1 June) has passed.
  assert.deepEqual(nextStep(child({ status: "new", dob: new Date(2026, 4, 1).toISOString() }), today), {
    text: "Screen now (past 1 month of age)",
    urgent: true,
  });
  assert.match(nextStep(child({ status: "new", dob: new Date(2026, 5, 1).toISOString() }), today).text, /^Screen by /);
});

test("to-do wording is singular/plural correct", () => {
  const base = { childId: "c", childName: "Baby", childCode: null, village: null, ashaName: null, date: null, severity: "high" };
  assert.equal(alertText({ ...base, kind: "visitOverdue", days: 1 }).problem, "Home visit 1 day overdue.");
  assert.equal(alertText({ ...base, kind: "referralStale", days: 21 }).problem, "Referred 21 days ago. No hospital appointment yet.");
});
