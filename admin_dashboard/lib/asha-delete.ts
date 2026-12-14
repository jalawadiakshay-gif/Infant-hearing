/**
 * When may an ASHA worker's account be deleted?
 *
 * Only when the worker has no records at all (a mistake or a test account).
 * A worker with babies (registered or assigned), screenings, referrals or
 * home visits is disabled instead: deleting would leave those babies without
 * an ASHA worker to follow them up, and records would lose the name of the
 * person who made them. Assigned babies can first be moved to another worker.
 */

export type AshaRecordCounts = {
  babies: number;
  screenings: number;
  referrals: number;
  visits: number;
  /** Babies registered by their families and assigned to the worker. */
  assigned?: number;
};

/** Plain-language reasons the account cannot be deleted; empty = it can. */
export function deletionBlockers(c: AshaRecordCounts): string[] {
  const n = (k: number, one: string, many: string) => `${k} ${k === 1 ? one : many}`;
  const out: string[] = [];
  if (c.babies > 0) out.push(n(c.babies, "baby registered", "babies registered"));
  if ((c.assigned ?? 0) > 0) out.push(n(c.assigned ?? 0, "baby assigned", "babies assigned"));
  if (c.screenings > 0) out.push(n(c.screenings, "screening done", "screenings done"));
  if (c.referrals > 0) out.push(n(c.referrals, "hospital referral", "hospital referrals"));
  if (c.visits > 0) out.push(n(c.visits, "home visit", "home visits"));
  return out;
}
