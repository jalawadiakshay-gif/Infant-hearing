export const dynamic = "force-dynamic";

import { NextResponse } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import { db } from "@/lib/firebase-admin";
import { requireAdmin } from "@/lib/require-admin";
import { iso, serverError } from "@/lib/server/records";
import { recordAudit } from "@/lib/server/audit";
import { parseAppConfig, type StoredAppConfig } from "@/lib/app-config";

const ref = () => db.collection("config").doc("app");

/** The current "please update" settings (null if never saved). */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const snap = await ref().get();
    const d = snap.data();
    const config: StoredAppConfig | null = d
      ? {
          latestBuild: typeof d.latestBuild === "number" ? d.latestBuild : 0,
          latestVersion: typeof d.latestVersion === "string" ? d.latestVersion : "",
          minBuild: typeof d.minBuild === "number" ? d.minBuild : null,
          downloadUrl: typeof d.downloadUrl === "string" ? d.downloadUrl : null,
          message: typeof d.message === "string" ? d.message : null,
          updatedAt: iso(d.updatedAt),
          updatedBy: typeof d.updatedBy === "string" ? d.updatedBy : null,
        }
      : null;
    return Response.json({ config });
  } catch (err) {
    return serverError("api/app-config GET", err);
  }
}

/** Saves the settings. Every phone with the app reads them within seconds. */
export async function POST(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Invalid JSON body" }, { status: 400 });
  }
  const parsed = parseAppConfig(body);
  if ("error" in parsed) return NextResponse.json({ error: parsed.error }, { status: 400 });

  try {
    const c = parsed.config;
    // The whole document is replaced: a cleared field must not linger.
    await ref().set({
      latestBuild: c.latestBuild,
      latestVersion: c.latestVersion,
      minBuild: c.minBuild,
      downloadUrl: c.downloadUrl,
      message: c.message,
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: auth.user.email ?? auth.user.uid,
    });
    await recordAudit(auth.user, "app.config", { label: `App ${c.latestVersion} (build ${c.latestBuild})` }, {
      latestBuild: c.latestBuild,
      latestVersion: c.latestVersion,
      minBuild: c.minBuild,
    });
    return NextResponse.json({ ok: true });
  } catch (err) {
    return serverError("api/app-config POST", err);
  }
}
