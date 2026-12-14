/**
 * Deleting a parent's account and everything it holds (Google Play account
 * deletion rule, DPDP Act right to erasure).
 *
 * Parents ask for it in the app (Profile → Delete my account, which sets
 * users/{uid}.deletionRequestedAt) or by e-mail / phone (see the public
 * /delete-account page). The app itself can never delete records (security
 * rules), so an administrator does it here with the Admin SDK.
 *
 * Only parent accounts: ASHA worker accounts belong to the programme and are
 * handled on the ASHA workers page (lib/asha-delete.ts).
 */

export const DELETION_REASONS = {
  app_request: "Asked in the app",
  contact_request: "Asked by e-mail, phone or in person",
  other: "Other reason (e.g. duplicate or test account)",
} as const;

export type DeletionReason = keyof typeof DELETION_REASONS;

/** The word the administrator must type to confirm. */
export const CONFIRM_WORD = "DELETE";

export function isDeletionReason(v: unknown): v is DeletionReason {
  return typeof v === "string" && Object.prototype.hasOwnProperty.call(DELETION_REASONS, v);
}

/** Roles whose accounts may be deleted here (a profile without a role is a parent). */
export function isDeletableRole(role: unknown): boolean {
  return role == null || role === "parent";
}

interface Owned {
  id: string;
}

export interface DeletionInput {
  children: (Owned & { createdBy: string | null })[];
  screenings: (Owned & { childId: string | null; conductedBy: string | null })[];
  followups: (Owned & { childId: string | null; ashaId: string | null })[];
  referrals: (Owned & { childId: string | null; ashaId: string | null })[];
}

export interface DeletionPlan {
  childIds: string[];
  screeningIds: string[];
  followupIds: string[];
  referralIds: string[];
}

/**
 * Every record that belongs to the account: the babies it registered, and
 * all screenings, home visits and referrals of those babies or made by it.
 * Records of other babies are never included.
 */
export function planAccountDeletion(uid: string, records: DeletionInput): DeletionPlan {
  const childIds = unique(records.children.filter((c) => c.createdBy === uid).map((c) => c.id));
  const babies = new Set(childIds);
  const ofBaby = (childId: string | null) => childId != null && babies.has(childId);
  return {
    childIds,
    screeningIds: unique(records.screenings.filter((s) => ofBaby(s.childId) || s.conductedBy === uid).map((s) => s.id)),
    followupIds: unique(records.followups.filter((f) => ofBaby(f.childId) || f.ashaId === uid).map((f) => f.id)),
    referralIds: unique(records.referrals.filter((r) => ofBaby(r.childId) || r.ashaId === uid).map((r) => r.id)),
  };
}

/** Splits a list for Firestore `in` queries (at most 30 values each). */
export function chunks<T>(items: T[], size = 30): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

function unique(ids: string[]): string[] {
  return [...new Set(ids)];
}
