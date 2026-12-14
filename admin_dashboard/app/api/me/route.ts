export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";

/**
 * Lets the dashboard confirm the signed-in account may use it, and how:
 * role "admin" (everything) or "viewer" (read-only, maybe one district).
 */
export async function GET(req: Request) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  return Response.json({ ok: true, email: auth.user.email ?? null, role: auth.role, district: auth.district });
}
