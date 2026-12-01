// Plain-language wording used across the dashboard, so every page explains
// results and tasks the same way.
import type { AttentionItem, ChildRow, ResultLevel } from "./types";

export const TEST_NAME: Record<"q" | "boa", string> = {
  q: "Questionnaire",
  boa: "BOA hearing test",
};

export const TEST_HELP: Record<"q" | "boa", string> = {
  q: "Questions about how the baby reacts to sounds, answered with the parent",
  boa: "The baby's reactions to test sounds, watched on camera",
};

/** What each result means, and what should happen next. */
export const RESULT_HELP: Record<ResultLevel, { meaning: string; next: string }> = {
  pass: { meaning: "The baby responded to sound.", next: "No action now. Routine check at the next visit." },
  monitor: { meaning: "Some concern in the screening.", next: "Repeat the screening in about 1 month." },
  refer: { meaning: "Possible hearing problem.", next: "Needs a hospital hearing test (OAE / ABR)." },
  new: { meaning: "Registered, not screened yet.", next: "Screen the baby, ideally by 1 month of age." },
};

export function plural(n: number, one: string, many = `${one}s`): string {
  return `${n} ${n === 1 ? one : many}`;
}

/** A to-do item as a short problem + what to do about it. */
export function alertText(a: AttentionItem): { problem: string; action: string } {
  switch (a.kind) {
    case "visitOverdue":
      return { problem: `Home visit ${plural(a.days, "day")} overdue.`, action: "Ask the ASHA worker to visit the family." };
    case "referralStale":
      return {
        problem: `Referred ${plural(a.days, "day")} ago. No hospital appointment yet.`,
        action: "Call the family and fix a hospital appointment.",
      };
    case "notScreened":
      return {
        problem: `Not screened. ${plural(a.days, "day")} past the 1-month goal.`,
        action: "Ask the ASHA worker to screen the baby.",
      };
    case "diagnosisOverdue":
      return {
        problem: `Refer result, but no hospital test result. ${plural(a.days, "day")} past the 3-month goal.`,
        action: "Arrange the hospital test, or record its result.",
      };
    case "interventionOverdue":
      return {
        problem: `Hearing loss confirmed, no support started. ${plural(a.days, "day")} past the 6-month goal.`,
        action: "Start early support (hearing aids, therapy).",
      };
  }
}

/**
 * The next thing that should happen for a baby (Babies list and baby record).
 * Order: confirmed hearing loss without support, a late home visit, a hospital
 * step waiting on someone, the next planned visit, then everything else.
 */
export function nextStep(c: ChildRow, today = new Date()): { text: string; urgent: boolean } {
  const start = new Date(today.getFullYear(), today.getMonth(), today.getDate());
  const short = (d: Date) => d.toLocaleDateString("en-IN", { day: "numeric", month: "short" });
  const r = c.latestReferral;
  const visit = c.nextVisit ? new Date(c.nextVisit) : null;

  if (r?.outcome === "hearing_loss") {
    return r.status === "resolved"
      ? { text: "Receiving early support", urgent: false }
      : { text: "Start early support (hearing aids, therapy)", urgent: true };
  }
  if (visit && visit < start) return { text: `Home visit overdue (${short(visit)})`, urgent: true };
  if (r && r.status !== "resolved") {
    if (r.outcome === "repeat") return { text: "Repeat the hospital test", urgent: true };
    if (r.outcome == null && r.status === "pending") return { text: "Fix a hospital appointment", urgent: true };
  }
  if (visit) return { text: `Home visit on ${short(visit)}`, urgent: false };
  if (r && r.status !== "resolved") {
    if (r.outcome === "normal") return { text: "Normal hearing at hospital", urgent: false };
    switch (r.status) {
      case "scheduled":
        return { text: "Hospital appointment fixed", urgent: false };
      case "visited":
        return { text: "Waiting for the hospital result", urgent: false };
      case "tested":
        return { text: "Record the hospital result", urgent: false };
    }
  }
  if (r?.outcome === "normal") return { text: "Normal hearing at hospital", urgent: false };
  if (r?.status === "resolved" && c.status === "refer") return { text: "Referral closed", urgent: false };

  switch (c.status) {
    case "refer":
      return { text: "Hospital hearing test", urgent: true };
    case "monitor":
      return { text: "Re-check in about 1 month", urgent: false };
    case "new": {
      if (!c.dob) return { text: "Screen the baby", urgent: false };
      const born = new Date(c.dob);
      const goal = new Date(born.getFullYear(), born.getMonth() + 1, born.getDate());
      return goal < start
        ? { text: "Screen now (past 1 month of age)", urgent: true }
        : { text: `Screen by ${short(goal)}`, urgent: false };
    }
    default:
      return { text: "No action needed", urgent: false };
  }
}
