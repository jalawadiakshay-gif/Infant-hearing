/**
 * Who may use the dashboard, and what they see.
 *
 * - Administrators (custom claim `admin: true`, or an e-mail listed in
 *   ADMIN_EMAILS) see and change everything.
 * - Viewers (custom claim `viewer: true`) — doctors, audiologists, district
 *   health officials — open records, reports and figures but change nothing.
 *   A viewer can be limited to one district (claim `district`): they then
 *   see only the babies looked after by ASHA workers of that district.
 *
 * The API routes enforce this on the server (lib/require-admin.ts); the
 * pages only hide what a viewer cannot use. Pure functions only, so they can
 * be tested without Firebase.
 */
import type { AppUser, ChildRow, FollowupRow, ReferralRow, ScreeningRow } from "@/lib/types";

export type StaffRole = "admin" | "viewer";

/** Pages only administrators can open (their API routes refuse viewers too). */
export const ADMIN_ONLY_PATHS = ["/account-deletion", "/activity", "/app-updates", "/dashboard-users"];

export function isAdminOnlyPath(pathname: string): boolean {
  return ADMIN_ONLY_PATHS.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}

/** The role and district limit given by a verified ID token's claims; null = no dashboard access. */
export function staffFromClaims(
  claims: { admin?: unknown; viewer?: unknown; district?: unknown },
  listedAsAdmin: boolean,
): { role: StaffRole; district: string | null } | null {
  if (claims.admin === true || listedAsAdmin) return { role: "admin", district: null };
  if (claims.viewer === true) {
    const district = typeof claims.district === "string" && claims.district.trim() !== "" ? claims.district.trim() : null;
    return { role: "viewer", district };
  }
  return null;
}

const norm = (s: string) => s.trim().toLowerCase();

/** True when a record of this district may be shown under the limit (no limit: always). */
export function inDistrict(value: string | null | undefined, limit: string | null): boolean {
  if (!limit) return true;
  return typeof value === "string" && value.trim() !== "" && norm(value) === norm(limit);
}

export interface ScopedData {
  ashas: AppUser[];
  children: ChildRow[];
  screenings: ScreeningRow[];
  referrals: ReferralRow[];
  followups: FollowupRow[];
}

/**
 * Only the babies of one district (the district of the ASHA worker who looks
 * after them), their screenings, referrals and visits, and that district's
 * ASHA workers. Babies without an ASHA worker have no district and are left
 * out. No limit: everything.
 */
export function scopeToDistrict<T extends ScopedData>(data: T, limit: string | null): T {
  if (!limit) return data;
  const children = data.children.filter((c) => inDistrict(c.district, limit));
  const ids = new Set(children.map((c) => c.childId));
  return {
    ...data,
    ashas: data.ashas.filter((a) => inDistrict(a.district, limit)),
    children,
    screenings: data.screenings.filter((s) => ids.has(s.childId)),
    referrals: data.referrals.filter((r) => ids.has(r.childId)),
    followups: data.followups.filter((f) => ids.has(f.childId)),
  };
}

/** Districts to choose from when limiting a viewer: those of the ASHA workers, sorted, without duplicates. */
export function districtChoices(ashas: { district?: string | null }[]): string[] {
  const byKey = new Map<string, string>();
  for (const a of ashas) {
    const d = a.district?.trim();
    if (d && !byKey.has(norm(d))) byKey.set(norm(d), d);
  }
  return [...byKey.values()].sort((a, b) => a.localeCompare(b));
}

export interface ViewerInput {
  email: string;
  name: string;
  /** Job and place, shown on the Dashboard users page ("ENT surgeon, District Hospital"). */
  title: string | null;
  district: string | null;
}

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
// App sign-ins of ASHA workers (see app/api/asha/route.ts).
const ASHA_EMAIL_DOMAIN = "@asha.baalshravya.app";

/** Checks the "Add a viewer" form; returns the clean values or a message for the person. */
export function parseViewerBody(body: unknown): { viewer: ViewerInput } | { error: string } {
  const b = (body ?? {}) as Record<string, unknown>;
  const text = (v: unknown) => (typeof v === "string" ? v.trim().replace(/\s+/g, " ") : "");
  const email = text(b.email).toLowerCase();
  if (!EMAIL_RE.test(email) || email.length > 254) return { error: "Enter the person's e-mail address" };
  if (email.endsWith(ASHA_EMAIL_DOMAIN)) return { error: "That is an ASHA worker's app sign-in, not an e-mail address" };
  const name = text(b.name);
  if (name.length < 2 || name.length > 80) return { error: "Enter the person's name" };
  const title = text(b.title);
  if (title.length > 80) return { error: "Keep the job title under 80 characters" };
  const district = text(b.district);
  if (district.length > 60) return { error: "Unknown district" };
  return { viewer: { email, name, title: title || null, district: district || null } };
}
