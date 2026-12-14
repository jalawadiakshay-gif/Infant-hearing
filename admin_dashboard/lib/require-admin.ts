import { NextResponse } from "next/server";
import type { DecodedIdToken } from "firebase-admin/auth";
import { getAdminAuth } from "@/lib/firebase-admin";
import { staffFromClaims, type StaffRole } from "@/lib/staff";

/**
 * Server-side guards for every /api route.
 *
 * The dashboard's client-side AuthProvider only hides the UI — without these
 * checks the API routes (which use the Admin SDK and bypass Firestore rules)
 * would serve every child's health record to anyone who calls them.
 *
 * - requireAdmin: administrators only (custom claim `admin: true`, or an
 *   e-mail in the ADMIN_EMAILS env var, comma-separated). Every change goes
 *   through this.
 * - requireStaff: administrators and read-only viewers (custom claim
 *   `viewer: true`, maybe limited to a `district`; see lib/staff.ts). Only
 *   for reading; the route must limit what it returns to `district`.
 */
export async function requireAdmin(req: Request): Promise<{ user: DecodedIdToken } | { error: NextResponse }> {
  const staff = await requireStaff(req);
  if ("error" in staff) return staff;
  if (staff.role !== "admin") return { error: forbidden() };
  return { user: staff.user };
}

export interface Staff {
  user: DecodedIdToken;
  role: StaffRole;
  /** Viewers limited to one district; null = all districts. */
  district: string | null;
}

export async function requireStaff(req: Request): Promise<Staff | { error: NextResponse }> {
  const header = req.headers.get("authorization") ?? "";
  const match = header.match(/^Bearer (.+)$/i);
  if (!match) {
    return { error: NextResponse.json({ error: "Unauthorized" }, { status: 401 }) };
  }

  let user: DecodedIdToken;
  try {
    // checkRevoked: access ends at once when an account is removed.
    user = await getAdminAuth().verifyIdToken(match[1], true);
  } catch {
    return { error: NextResponse.json({ error: "Unauthorized" }, { status: 401 }) };
  }

  const staff = staffFromClaims({ admin: user.admin, viewer: user.viewer, district: user.district }, isAdminEmail(user.email));
  if (!staff) return { error: forbidden() };
  return { user, ...staff };
}

const forbidden = () => NextResponse.json({ error: "Forbidden" }, { status: 403 });

/** True for an e-mail listed in the ADMIN_EMAILS setting (comma-separated). */
export function isAdminEmail(email: string | null | undefined): boolean {
  if (!email) return false;
  return adminEmails().includes(email.toLowerCase());
}

/** The e-mails listed in ADMIN_EMAILS, lower case. */
export function adminEmails(): string[] {
  return (process.env.ADMIN_EMAILS ?? "")
    .split(",")
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
}
