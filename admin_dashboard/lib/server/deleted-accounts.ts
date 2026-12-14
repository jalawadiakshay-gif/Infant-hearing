// Accounts deleted from the dashboard, kept in Firestore `deletedAccounts`
// by their random account ID with only the time of deletion. A phone that
// still holds a deleted account's records looks its own ID up there (the
// security rules allow reading one document by ID, never listing) and
// removes the records, files and reminders it kept for that account — also
// when Firebase had already signed the account out on that phone.
import { FieldValue } from "firebase-admin/firestore";
import { db } from "@/lib/firebase-admin";

/**
 * Call after the sign-in was deleted. Safe to repeat. Throws when it cannot be
 * written, so a retry of the deletion writes it again.
 */
export async function markAccountDeleted(uid: string): Promise<void> {
  await db.collection("deletedAccounts").doc(uid).set({ deletedAt: FieldValue.serverTimestamp() });
}
