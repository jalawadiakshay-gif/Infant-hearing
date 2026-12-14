// What a signed-in dashboard user may read (see lib/staff.ts).
import { db } from "@/lib/firebase-admin";
import type { Staff } from "@/lib/require-admin";
import type { Records } from "@/lib/server/records";
import { inDistrict, scopeToDistrict } from "@/lib/staff";

/**
 * The records a dashboard user may see: everything for administrators; for
 * viewers their district's babies (if limited) and, of all accounts, only the
 * ASHA workers they may see — never the list of parents.
 */
export function scopeRecords(records: Records, staff: Staff): Records {
  if (staff.role === "admin") return records;
  const scoped = scopeToDistrict(records, staff.district);
  return { ...scoped, users: new Map(scoped.ashas.map((a) => [a.uid, a])) };
}

/**
 * Whether the user may open this baby's records (e.g. a report PDF): the
 * district of the ASHA worker who looks after the baby — the assigned one,
 * else the one who registered it — as in loadRecords().
 */
export async function maySeeChild(staff: Staff, childId: unknown): Promise<boolean> {
  if (staff.role === "admin" || !staff.district) return true;
  if (typeof childId !== "string" || childId === "") return false;
  const child = (await db.collection("children").doc(childId).get()).data();
  if (!child) return false;
  const assigned = typeof child.assignedAsha === "string" && child.assignedAsha !== "" ? child.assignedAsha : null;
  const carerUid = assigned ?? (typeof child.createdBy === "string" ? child.createdBy : "");
  if (!carerUid) return false;
  const carer = (await db.collection("users").doc(carerUid).get()).data();
  if (!carer || (!assigned && carer.role !== "asha")) return false;
  return inDistrict(typeof carer.district === "string" ? carer.district : null, staff.district);
}
