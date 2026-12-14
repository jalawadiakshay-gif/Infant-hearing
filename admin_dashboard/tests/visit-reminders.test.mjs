// WhatsApp reminders to ASHA workers about overdue home visits.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import { whatsappLink } from "../lib/share.ts";
import {
  MAX_VISITS_IN_MESSAGE,
  overdueByWorker,
  parseRemindBody,
  visitReminderMessage,
  visitWorkerFor,
} from "../lib/visit-reminders.ts";

const visit = (workerUid, daysOverdue, extra = {}) => ({
  childCode: `BSV-KA-2611-${String(daysOverdue).padStart(6, "0")}`,
  village: "Hosur",
  isOverdue: daysOverdue > 0,
  daysOverdue,
  workerUid,
  ...extra,
});

const workers = [
  { uid: "w1", name: "Sunita", phone: "9876543210" },
  { uid: "w2", name: "Asha", phone: "9123456780" },
  { uid: "w3", name: "Kavya", phone: "9988776655", disabled: true },
];

test("who should do a visit: its ASHA owner, else the baby's assigned worker", () => {
  assert.equal(visitWorkerFor({ uid: "w1", isAsha: true }, "w2"), "w1");
  // Planned by the family's own screening: the worker assigned to the baby.
  assert.equal(visitWorkerFor({ uid: "parent1", isAsha: false }, "w2"), "w2");
  assert.equal(visitWorkerFor({ uid: "parent1", isAsha: false }, null), null);
  assert.equal(visitWorkerFor({ uid: "", isAsha: true }, "w2"), "w2");
});

test("overdue visits are grouped per worker, the busiest first", () => {
  const { reminders, withoutWorker } = overdueByWorker(
    [
      visit("w2", 3),
      visit("w1", 2),
      visit("w2", 12),
      visit("w1", 0), // planned, not overdue
      visit(null, 5), // family without a worker
      visit("gone", 9), // worker profile deleted
      visit("w3", 1),
    ],
    workers,
  );
  assert.deepEqual(
    reminders.map((r) => [r.worker.uid, r.visits.map((v) => v.daysOverdue)]),
    [
      ["w2", [12, 3]],
      ["w1", [2]],
      ["w3", [1]],
    ],
  );
  assert.equal(withoutWorker, 2);
  assert.equal(reminders[2].worker.disabled, true);
});

test("equal counts: the oldest overdue visit first, then by name", () => {
  const { reminders } = overdueByWorker([visit("w1", 4), visit("w2", 4), visit("w3", 9)], workers);
  assert.deepEqual(
    reminders.map((r) => r.worker.uid),
    ["w3", "w2", "w1"],
  );
});

test("the message lists ID, village and delay only", () => {
  const text = visitReminderMessage(" Sunita ", [visit("w1", 12), visit("w1", 1, { village: null, childCode: null })]);
  assert.equal(
    text,
    [
      "Namaste Sunita,",
      "",
      "2 home visits in the Baalshravya app are overdue:",
      "• BSV-KA-2611-000012, Hosur – 12 days late",
      "• Baby – 1 day late",
      "",
      'Please visit these babies soon. In the app, open Follow-ups and tap "Mark done" after each visit.',
      "",
      "Thank you,",
      "Baalshravya programme team",
    ].join("\n"),
  );
  assert.match(visitReminderMessage("", [visit("w1", 3)]), /^Namaste,\n\n1 home visit in the Baalshravya app is overdue:/);
});

test("a long list is cut and the rest counted", () => {
  const many = Array.from({ length: MAX_VISITS_IN_MESSAGE + 3 }, (_, i) => visit("w1", 20 - i));
  const text = visitReminderMessage("Sunita", many);
  assert.equal(text.split("\n").filter((l) => l.startsWith("• ")).length, MAX_VISITS_IN_MESSAGE);
  assert.match(text, /^13 home visits in the Baalshravya app are overdue:$/m);
  assert.match(text, /^…and 3 more visits\.$/m);
});

test("every language uses the app's own words, and fits in a WhatsApp link", () => {
  const visits = Array.from({ length: 12 }, (_, i) => visit("w1", i + 1));
  const words = {
    hi: ["नमस्ते Sunita,", "फॉलो-अप", "पूरा करें", "12 घर पर मुलाक़ातों", "…और 2 अन्य।"],
    kn: ["ನಮಸ್ಕಾರ Sunita,", "ಅನುಸರಣೆ", "ಪೂರ್ಣಗೊಳಿಸಿ", "12 ಮನೆ ಭೇಟಿಗಳ", "…ಮತ್ತು ಇನ್ನೂ 2 ಭೇಟಿಗಳು."],
    mr: ["नमस्कार Sunita,", "फॉलो-अप", "पूर्ण करा", "12 गृहभेटींची", "…आणि आणखी 2 भेटी."],
  };
  for (const [lang, expected] of Object.entries(words)) {
    const text = visitReminderMessage("Sunita", visits, lang);
    for (const w of expected) assert.ok(text.includes(w), `${lang}: ${w}`);
    const link = whatsappLink("9876543210", text);
    assert.ok(link?.startsWith("https://wa.me/919876543210?text="));
    assert.equal(decodeURIComponent(link.split("?text=")[1]), text);
  }
  assert.match(visitReminderMessage("Sunita", [visit("w1", 1)], "kn"), /1 ಮನೆ ಭೇಟಿಯ ದಿನಾಂಕ ಮೀರಿದೆ/);
});

test("the note of a sent reminder is checked", () => {
  assert.deepEqual(parseRemindBody({ ashaUid: "w1", visits: 3, language: "kn" }), { ashaUid: "w1", visits: 3, language: "kn" });
  assert.deepEqual(parseRemindBody({ ashaUid: "w1", visits: 3, language: "fr" }), { ashaUid: "w1", visits: 3, language: "en" });
  assert.ok("error" in parseRemindBody({ ashaUid: "../users", visits: 3 }));
  assert.ok("error" in parseRemindBody({ ashaUid: "w1", visits: 0 }));
  assert.ok("error" in parseRemindBody({ ashaUid: "w1", visits: 2.5 }));
  assert.ok("error" in parseRemindBody(null));
});
