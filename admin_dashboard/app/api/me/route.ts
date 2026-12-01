export const dynamic = "force-dynamic";

import { requireAdmin } from "@/lib/require-admin";

/** Lets the dashboard confirm the signed-in account is an administrator. */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  return Response.json({ ok: true, email: auth.user.email ?? null });
}
