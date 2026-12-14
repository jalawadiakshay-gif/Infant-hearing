export const dynamic = "force-dynamic";

import { randomBytes } from "node:crypto";
import { NextResponse } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import type { UserRecord } from "firebase-admin/auth";
import { db, getAdminAuth } from "@/lib/firebase-admin";
import { adminEmails, isAdminEmail, requireAdmin } from "@/lib/require-admin";
import { iso, serverError } from "@/lib/server/records";
import { recordAudit } from "@/lib/server/audit";
import { districtChoices, parseViewerBody } from "@/lib/staff";
import type { DashboardUser } from "@/lib/types";

/**
 * Read-only dashboard accounts (doctors, district officials). Access itself
 * is the custom claim `viewer` (+ `district`) on the Firebase account; the
 * Firestore collection `dashboardUsers` lists them for this page (Admin SDK
 * only — the security rules give the app no access).
 */
const registry = () => db.collection("dashboardUsers");
const UID_RE = /^[A-Za-z0-9_-]{1,128}$/;
const str = (v: unknown): string | null => (typeof v === "string" && v !== "" ? v : null);

/** Viewers, administrators (ADMIN_EMAILS) and the districts a viewer can be limited to. */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const [snap, ashas] = await Promise.all([registry().get(), db.collection("users").where("role", "==", "asha").get()]);
    const lastSignIn = new Map<string, string | null>();
    const uids = snap.docs.map((d) => d.id);
    for (let i = 0; i < uids.length; i += 100) {
      const { users } = await getAdminAuth().getUsers(uids.slice(i, i + 100).map((uid) => ({ uid })));
      for (const u of users) {
        lastSignIn.set(u.uid, u.metadata.lastSignInTime ? new Date(u.metadata.lastSignInTime).toISOString() : null);
      }
    }
    const viewers: DashboardUser[] = snap.docs
      .map((doc) => {
        const d = doc.data();
        return {
          uid: doc.id,
          email: str(d.email) ?? "",
          name: str(d.name) ?? "",
          title: str(d.title),
          district: str(d.district),
          addedAt: iso(d.addedAt),
          addedBy: str(d.addedBy),
          lastSignIn: lastSignIn.get(doc.id) ?? null,
        };
      })
      .sort((a, b) => a.name.localeCompare(b.name));
    return Response.json({
      viewers,
      admins: adminEmails(),
      districts: districtChoices(ashas.docs.map((d) => ({ district: str(d.data().district) }))),
    });
  } catch (err) {
    return serverError("api/staff GET", err);
  }
}

/**
 * Gives read-only access: creates a dashboard-only account for the e-mail (or
 * uses an existing one that is not an app account), sets the `viewer` claim
 * and returns a link for the person to choose their password.
 * Body: { email, name, title?, district? }.
 */
export async function POST(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Invalid JSON body" }, { status: 400 });
  }
  const parsed = parseViewerBody(body);
  if ("error" in parsed) return NextResponse.json({ error: parsed.error }, { status: 400 });
  const { email, name, title, district } = parsed.viewer;
  if (isAdminEmail(email)) {
    return NextResponse.json({ error: "This e-mail is already an administrator" }, { status: 409 });
  }

  try {
    const adminAuth = getAdminAuth();
    let account: UserRecord | null = null;
    try {
      account = await adminAuth.getUserByEmail(email);
    } catch (err) {
      if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
    }
    let createdNow = false;
    if (account) {
      if (account.customClaims?.admin === true) {
        return NextResponse.json({ error: "This e-mail is already an administrator" }, { status: 409 });
      }
      // A parent's or ASHA worker's app account never gets dashboard access.
      if ((await db.collection("users").doc(account.uid).get()).exists) {
        return NextResponse.json(
          { error: "This e-mail is used by a parent or ASHA worker in the app. Use a different e-mail for the dashboard." },
          { status: 409 },
        );
      }
      if (account.disabled) {
        return NextResponse.json({ error: "This account is disabled in Firebase Authentication" }, { status: 409 });
      }
    } else {
      // A random password nobody knows: the person chooses their own with the link.
      account = await adminAuth.createUser({ email, displayName: name, password: randomBytes(24).toString("base64url") });
      createdNow = true;
    }

    const claims: Record<string, unknown> = { ...(account.customClaims ?? {}), viewer: true };
    if (district) claims.district = district;
    else delete claims.district;
    await adminAuth.setCustomUserClaims(account.uid, claims);

    const ref = registry().doc(account.uid);
    const before = (await ref.get()).data();
    await ref.set({
      email,
      name,
      title,
      district,
      addedAt: FieldValue.serverTimestamp(),
      addedBy: auth.user.email ?? auth.user.uid,
      // Removing access deletes the account only if it was made here.
      createdHere: createdNow || before?.createdHere === true,
    });
    const resetLink = await adminAuth.generatePasswordResetLink(email);

    await recordAudit(auth.user, "staff.add", { uid: account.uid, label: `${name} · ${email}` }, {
      district: district ?? null,
      title: title ?? null,
    });
    return NextResponse.json({ ok: true, uid: account.uid, created: createdNow, resetLink });
  } catch (err) {
    return serverError("api/staff POST", err);
  }
}

/**
 * Ends a viewer's access at once: deletes the account if it was made for the
 * dashboard, otherwise removes the claims and signs it out everywhere.
 */
export async function DELETE(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  const uid = (new URL(req.url).searchParams.get("uid") ?? "").trim();
  if (!UID_RE.test(uid)) return NextResponse.json({ error: "uid is required" }, { status: 400 });

  try {
    const ref = registry().doc(uid);
    const entry = await ref.get();
    if (!entry.exists) return NextResponse.json({ error: "Not a dashboard viewer" }, { status: 404 });
    const d = entry.data() ?? {};

    const adminAuth = getAdminAuth();
    let account: UserRecord | null = null;
    try {
      account = await adminAuth.getUser(uid);
    } catch (err) {
      if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
    }
    if (account) {
      const appAccount = (await db.collection("users").doc(uid).get()).exists;
      if (d.createdHere === true && !appAccount) {
        await adminAuth.deleteUser(uid);
      } else {
        const rest = { ...(account.customClaims ?? {}) };
        delete rest.viewer;
        delete rest.district;
        await adminAuth.setCustomUserClaims(uid, Object.keys(rest).length > 0 ? rest : null);
        await adminAuth.revokeRefreshTokens(uid);
      }
    }
    await ref.delete();

    await recordAudit(auth.user, "staff.remove", { uid, label: `${str(d.name) ?? "Viewer"} · ${str(d.email) ?? ""}` });
    return NextResponse.json({ ok: true });
  } catch (err) {
    return serverError("api/staff DELETE", err);
  }
}
