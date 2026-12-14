/**
 * Assigning babies to ASHA workers.
 *
 * A baby registered by its family in the parent app has no ASHA worker until
 * the programme assigns one here. The assigned worker then sees the baby in
 * the app and can screen it, visit it and refer it (see firestore.rules).
 * Pure functions only, so they can be tested without Firebase.
 */

export interface AshaChoice {
  uid: string;
  name: string;
  ashaId: string | null;
  village: string | null;
  district: string | null;
  disabled: boolean;
}

export interface AssignableChild {
  childId: string;
  village: string | null;
  district: string | null;
  createdBy: string;
  registeredByRole: string | null;
  assignedAsha: { uid: string; disabled?: boolean } | null;
}

export type MatchReason = "village" | "district" | null;

/** A place name compared without case, extra spaces or punctuation ("Kalghatgi." = "kalghatgi"). */
export function placeKey(place: string | null | undefined): string {
  return (place ?? "")
    .normalize("NFC")
    .toLowerCase()
    .replace(/[.,;:'"()\-_/\\]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

/** True for a baby its family registered (not an ASHA worker). */
export function isFamilyRegistered(c: Pick<AssignableChild, "registeredByRole">): boolean {
  return c.registeredByRole !== "asha";
}

/** A family-registered baby that no (active) ASHA worker looks after. */
export function needsAsha(c: AssignableChild): boolean {
  return isFamilyRegistered(c) && (c.assignedAsha == null || c.assignedAsha.disabled === true);
}

/**
 * Active ASHA workers for a baby, best first: same village, then same
 * district, then everyone else by name. The worker who registered the baby is
 * left out (they already look after it).
 */
export function suggestAshas(child: AssignableChild, ashas: AshaChoice[]): { asha: AshaChoice; match: MatchReason }[] {
  const village = placeKey(child.village);
  const district = placeKey(child.district);
  const rank = (m: MatchReason) => (m === "village" ? 0 : m === "district" ? 1 : 2);
  return ashas
    .filter((a) => !a.disabled && a.uid !== child.createdBy)
    .map((asha) => {
      const match: MatchReason =
        village && placeKey(asha.village) === village
          ? "village"
          : district && placeKey(asha.district) === district
            ? "district"
            : null;
      return { asha, match };
    })
    .sort((a, b) => rank(a.match) - rank(b.match) || a.asha.name.localeCompare(b.asha.name));
}

export interface VillagePlan {
  /** Babies whose village has exactly one active ASHA worker. */
  matches: { childId: string; ashaUid: string }[];
  /** Babies without a village, or in a village no active worker covers. */
  noWorker: string[];
  /** Babies in a village with several active workers: choose on the baby's page. */
  several: string[];
}

/** For every baby that needs an ASHA worker, the one active worker of its village (if there is exactly one). */
export function planVillageMatches(children: AssignableChild[], ashas: AshaChoice[]): VillagePlan {
  const byVillage = new Map<string, AshaChoice[]>();
  for (const a of ashas) {
    const key = placeKey(a.village);
    if (a.disabled || !key) continue;
    byVillage.set(key, [...(byVillage.get(key) ?? []), a]);
  }
  const plan: VillagePlan = { matches: [], noWorker: [], several: [] };
  for (const c of children) {
    if (!needsAsha(c)) continue;
    const workers = byVillage.get(placeKey(c.village)) ?? [];
    if (workers.length === 1) plan.matches.push({ childId: c.childId, ashaUid: workers[0].uid });
    else if (workers.length === 0) plan.noWorker.push(c.childId);
    else plan.several.push(c.childId);
  }
  return plan;
}

/**
 * Whose work a visit is, for ASHA figures: the person who closed it, else its
 * owner (open visits, older records, visits closed by the dashboard).
 */
export function visitWorkerUid(f: { ashaId: string; completed: boolean; completedBy: string | null }): string {
  return f.completed && f.completedBy ? f.completedBy : f.ashaId;
}

/**
 * The ASHA worker who looked after a baby until now, whose open visits and
 * referrals move when the assignment changes: the assigned worker, else the
 * ASHA worker who registered the baby. A baby its family registered and no
 * worker was assigned to has none (the family's own records stay put).
 */
export function previousCarer(assignedAsha: string | null, createdBy: string, creatorRole: string | null): string | null {
  if (assignedAsha) return assignedAsha;
  return creatorRole === "asha" && createdBy ? createdBy : null;
}

/**
 * Who takes over a baby's open visits and referrals when its assignment
 * changes: the new worker, or — when the assignment is removed — whoever
 * registered the baby. Records of others (e.g. the family's own) stay put.
 */
export function newOwnerOfOpenWork(createdBy: string, newAsha: string | null): string {
  return newAsha ?? createdBy;
}

export const MAX_ASSIGN_ITEMS = 200;
export const ID_RE = /^[A-Za-z0-9_-]{1,128}$/;

export type AssignItem = { childId: string; ashaUid: string | null };

/** Validates the body of POST /api/children/assign; returns the items or an error message. */
export function parseAssignBody(body: unknown): { items: AssignItem[] } | { error: string } {
  const raw = (body as { items?: unknown } | null)?.items;
  if (!Array.isArray(raw) || raw.length === 0) return { error: "Choose at least one baby" };
  if (raw.length > MAX_ASSIGN_ITEMS) return { error: `At most ${MAX_ASSIGN_ITEMS} babies at a time` };
  const items: AssignItem[] = [];
  const seen = new Set<string>();
  for (const it of raw) {
    const childId = typeof (it as AssignItem)?.childId === "string" ? (it as AssignItem).childId.trim() : "";
    const ashaRaw = (it as AssignItem)?.ashaUid;
    const ashaUid = ashaRaw == null || ashaRaw === "" ? null : typeof ashaRaw === "string" ? ashaRaw.trim() : "";
    if (!ID_RE.test(childId)) return { error: "A baby ID is missing or invalid" };
    if (ashaUid !== null && !ID_RE.test(ashaUid)) return { error: "An ASHA worker ID is invalid" };
    if (seen.has(childId)) return { error: "The same baby appears twice" };
    seen.add(childId);
    items.push({ childId, ashaUid });
  }
  return { items };
}
