export const dynamic = "force-dynamic";

import { requireAdmin } from "@/lib/require-admin";
import { loadRecords, serverError } from "@/lib/server/records";

/** Every registered child (no silent cap), newest first. */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const { children } = await loadRecords();
    children.sort((a, b) => (b.createdAt ?? "").localeCompare(a.createdAt ?? ""));
    return Response.json({ children, total: children.length });
  } catch (err) {
    return serverError("api/children", err);
  }
}
