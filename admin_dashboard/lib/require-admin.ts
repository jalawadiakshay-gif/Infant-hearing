import { NextResponse } from "next/server";
import type { DecodedIdToken } from "firebase-admin/auth";
import { getAdminAuth } from "@/lib/firebase-admin";

/**
 * Server-side guard for every /api route.
 *
 * The dashboard's client-side AuthProvider only hides the UI — without this
 * check the API routes (which use the Admin SDK and bypass Firestore rules)
 * would serve every child's health record to anyone who calls them.
 *
 * A caller is accepted when its Firebase ID token is valid AND either:
 *   - the user has the custom claim `admin: true`, or
 *   - the user's email is listed in the ADMIN_EMAILS env var (comma-separated).
 */
export async function requireAdmin(
  req: Request
): Promise<{ user: DecodedIdToken } | { error: NextResponse }> {
  const header = req.headers.get("authorization") ?? "";
  const match = header.match(/^Bearer (.+)$/i);
  if (!match) {
    return { error: NextResponse.json({ error: "Unauthorized" }, { status: 401 }) };
  }

  let user: DecodedIdToken;
  try {
    user = await getAdminAuth().verifyIdToken(match[1], true);
  } catch {
    return { error: NextResponse.json({ error: "Unauthorized" }, { status: 401 }) };
  }

  const allowed = (process.env.ADMIN_EMAILS ?? "")
    .split(",")
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);

  const isAdmin =
    user.admin === true ||
    (user.email != null && allowed.includes(user.email.toLowerCase()));

  if (!isAdmin) {
    return { error: NextResponse.json({ error: "Forbidden" }, { status: 403 }) };
  }
  return { user };
}
