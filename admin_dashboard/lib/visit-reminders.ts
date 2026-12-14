/**
 * WhatsApp reminders to ASHA workers about home visits that are overdue.
 *
 * As with the sign-in details (lib/share.ts), the admin's own WhatsApp opens
 * with the message already written to the worker's number and the admin
 * presses Send. Nothing is sent automatically and no SMS service is used.
 *
 * The message names each baby only by its Baalshravya ID and village — no
 * name, phone number or result — because WhatsApp messages are often read on
 * shared phones. The worker sees the details in the app (Follow-ups).
 * Pure functions only, so they can be tested without Firebase.
 */

export type ReminderLanguage = "en" | "hi" | "kn" | "mr";

export const REMINDER_LANGUAGES: { value: ReminderLanguage; label: string }[] = [
  { value: "en", label: "English" },
  { value: "hi", label: "हिंदी (Hindi)" },
  { value: "kn", label: "ಕನ್ನಡ (Kannada)" },
  { value: "mr", label: "मराठी (Marathi)" },
];

export function isReminderLanguage(v: unknown): v is ReminderLanguage {
  return v === "en" || v === "hi" || v === "kn" || v === "mr";
}

/** At most this many babies are listed; the rest are counted ("…and 3 more"). */
export const MAX_VISITS_IN_MESSAGE = 10;

/**
 * The ASHA worker who should do an open visit: the visit's owner when that is
 * an ASHA worker; otherwise (a visit planned by the family's own screening)
 * the worker responsible for the baby — the one assigned on the dashboard.
 * Null when the family has no ASHA worker.
 */
export function visitWorkerFor(owner: { uid: string; isAsha: boolean }, babyAshaUid: string | null): string | null {
  if (owner.isAsha && owner.uid) return owner.uid;
  return babyAshaUid || null;
}

export interface ReminderVisit {
  childCode: string | null;
  village: string | null;
  daysOverdue: number;
}

export interface OverdueVisitLike extends ReminderVisit {
  isOverdue: boolean;
  workerUid: string | null;
}

export interface ReminderWorker {
  uid: string;
  name: string;
  phone: string;
  disabled?: boolean;
}

export interface WorkerReminder<V> {
  worker: ReminderWorker;
  /** Most overdue first. */
  visits: V[];
}

/**
 * Overdue visits grouped by the ASHA worker who should do them; the workers
 * with the most overdue visits first. Visits of babies without a (known)
 * worker are only counted: those babies need a worker assigned first.
 */
export function overdueByWorker<V extends OverdueVisitLike>(
  followups: V[],
  workers: ReminderWorker[],
): { reminders: WorkerReminder<V>[]; withoutWorker: number } {
  const byUid = new Map(workers.map((w) => [w.uid, w]));
  const groups = new Map<string, V[]>();
  let withoutWorker = 0;
  for (const f of followups) {
    if (!f.isOverdue) continue;
    if (!f.workerUid || !byUid.has(f.workerUid)) {
      withoutWorker++;
      continue;
    }
    const list = groups.get(f.workerUid);
    if (list) list.push(f);
    else groups.set(f.workerUid, [f]);
  }
  const reminders = [...groups].map(([uid, visits]) => ({
    worker: byUid.get(uid)!,
    visits: [...visits].sort((a, b) => b.daysOverdue - a.daysOverdue),
  }));
  reminders.sort(
    (a, b) =>
      b.visits.length - a.visits.length ||
      b.visits[0].daysOverdue - a.visits[0].daysOverdue ||
      a.worker.name.localeCompare(b.worker.name),
  );
  return { reminders, withoutWorker };
}

interface Texts {
  hello: string;
  intro: (n: number) => string;
  late: (days: number) => string;
  baby: string;
  more: (n: number) => string;
  ask: string;
  thanks: string;
  team: string;
}

// Wording follows the app: "Follow-ups" tab, "Mark done" button, "home visit".
const TEXTS: Record<ReminderLanguage, Texts> = {
  en: {
    hello: "Namaste",
    intro: (n) =>
      n === 1 ? "1 home visit in the Baalshravya app is overdue:" : `${n} home visits in the Baalshravya app are overdue:`,
    late: (d) => (d === 1 ? "1 day late" : `${d} days late`),
    baby: "Baby",
    more: (n) => (n === 1 ? "…and 1 more visit." : `…and ${n} more visits.`),
    ask: 'Please visit these babies soon. In the app, open Follow-ups and tap "Mark done" after each visit.',
    thanks: "Thank you,",
    team: "Baalshravya programme team",
  },
  hi: {
    hello: "नमस्ते",
    intro: (n) =>
      n === 1
        ? "Baalshravya ऐप में 1 घर पर मुलाक़ात की तारीख निकल चुकी है:"
        : `Baalshravya ऐप में ${n} घर पर मुलाक़ातों की तारीख निकल चुकी है:`,
    late: (d) => `${d} दिन की देरी`,
    baby: "बच्चा",
    more: (n) => `…और ${n} अन्य।`,
    ask: 'कृपया इन बच्चों से जल्द मिलें। ऐप में "फॉलो-अप" खोलें और हर मुलाक़ात के बाद "पूरा करें" दबाएँ।',
    thanks: "धन्यवाद,",
    team: "Baalshravya कार्यक्रम टीम",
  },
  kn: {
    hello: "ನಮಸ್ಕಾರ",
    intro: (n) =>
      n === 1
        ? "Baalshravya ಆ್ಯಪ್‌ನಲ್ಲಿ 1 ಮನೆ ಭೇಟಿಯ ದಿನಾಂಕ ಮೀರಿದೆ:"
        : `Baalshravya ಆ್ಯಪ್‌ನಲ್ಲಿ ${n} ಮನೆ ಭೇಟಿಗಳ ದಿನಾಂಕ ಮೀರಿದೆ:`,
    late: (d) => `${d} ದಿನ ತಡ`,
    baby: "ಮಗು",
    more: (n) => (n === 1 ? "…ಮತ್ತು ಇನ್ನೂ 1 ಭೇಟಿ." : `…ಮತ್ತು ಇನ್ನೂ ${n} ಭೇಟಿಗಳು.`),
    ask: 'ದಯವಿಟ್ಟು ಈ ಮಕ್ಕಳನ್ನು ಬೇಗ ಭೇಟಿ ಮಾಡಿ. ಆ್ಯಪ್‌ನಲ್ಲಿ "ಅನುಸರಣೆ" ತೆರೆಯಿರಿ ಮತ್ತು ಪ್ರತಿ ಭೇಟಿಯ ನಂತರ "ಪೂರ್ಣಗೊಳಿಸಿ" ಒತ್ತಿರಿ.',
    thanks: "ಧನ್ಯವಾದಗಳು,",
    team: "Baalshravya ಕಾರ್ಯಕ್ರಮ ತಂಡ",
  },
  mr: {
    hello: "नमस्कार",
    intro: (n) =>
      n === 1
        ? "Baalshravya अॅपमधील 1 गृहभेटीची तारीख उलटून गेली आहे:"
        : `Baalshravya अॅपमधील ${n} गृहभेटींची तारीख उलटून गेली आहे:`,
    late: (d) => `${d} दिवस उशीर`,
    baby: "बाळ",
    more: (n) => (n === 1 ? "…आणि आणखी 1 भेट." : `…आणि आणखी ${n} भेटी.`),
    ask: 'कृपया या बाळांना लवकर भेट द्या. अॅपमध्ये "फॉलो-अप" उघडा आणि प्रत्येक भेटीनंतर "पूर्ण करा" दाबा.',
    thanks: "धन्यवाद,",
    team: "Baalshravya कार्यक्रम टीम",
  },
};

/** The reminder for one worker, listing their overdue visits (most overdue first). */
export function visitReminderMessage(workerName: string, visits: ReminderVisit[], lang: ReminderLanguage = "en"): string {
  const t = TEXTS[lang];
  const name = workerName.trim();
  const shown = visits.slice(0, MAX_VISITS_IN_MESSAGE);
  const lines = shown.map((v) => {
    const place = [v.childCode?.trim() || t.baby, v.village?.trim()].filter(Boolean).join(", ");
    return `• ${place} – ${t.late(v.daysOverdue)}`;
  });
  const rest = visits.length - shown.length;
  return [
    `${t.hello}${name ? ` ${name}` : ""},`,
    "",
    t.intro(visits.length),
    ...lines,
    ...(rest > 0 ? [t.more(rest)] : []),
    "",
    t.ask,
    "",
    t.thanks,
    t.team,
  ].join("\n");
}

/** Body of POST /api/followups/remind (records that a reminder was opened). */
export function parseRemindBody(body: unknown): { ashaUid: string; visits: number; language: ReminderLanguage } | { error: string } {
  const b = (body ?? {}) as Record<string, unknown>;
  const ashaUid = typeof b.ashaUid === "string" ? b.ashaUid.trim() : "";
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(ashaUid)) return { error: "ashaUid is required" };
  const visits = b.visits;
  if (typeof visits !== "number" || !Number.isInteger(visits) || visits < 1 || visits > 10000) {
    return { error: "visits must be a positive whole number" };
  }
  const language = isReminderLanguage(b.language) ? b.language : "en";
  return { ashaUid, visits, language };
}
