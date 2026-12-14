export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";
import { maySeeChild } from "@/lib/server/scope";
import { db, getBucket } from "@/lib/firebase-admin";
import { serverError } from "@/lib/server/records";
import { recordAudit } from "@/lib/server/audit";

const NOT_UPLOADED =
  "The PDF report of this screening has not reached the server yet. The app uploads it automatically " +
  "as soon as the phone that did the screening is online.";

const isPdf = (b: Buffer) => b.length > 5 && b.subarray(0, 5).toString("latin1") === "%PDF-";

/**
 * The PDF report exactly as the app made it, from Firebase Storage
 * (screenings/{id}/report.pdf). Served through the dashboard so only
 * signed-in administrators and viewers (of the baby's district) can read it.
 */
export async function GET(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  try {
    const { id } = await params;
    if (!id || !/^[A-Za-z0-9_-]{1,128}$/.test(id)) {
      return Response.json({ error: "Invalid screening ID" }, { status: 400 });
    }

    const snap = await db.collection("screenings").doc(id).get();
    const data = snap.data() ?? {};
    // A viewer limited to a district gets "not found" for other districts.
    if (!snap.exists || !(await maySeeChild(auth, data.childId))) {
      return Response.json({ error: "Screening not found" }, { status: 404 });
    }

    const bucket = getBucket();
    let pdf: Buffer | null = null;
    try {
      const [file] = await bucket.file(`screenings/${id}/report.pdf`).download();
      if (isPdf(file)) pdf = file;
    } catch (err) {
      if ((err as { code?: number }).code !== 404) console.error("[api/screenings/report] storage", err);
    }
    // Older uploads: the download link saved on the screening (this bucket only).
    if (!pdf && typeof data.pdfUrl === "string") pdf = await fetchStoredPdf(data.pdfUrl, bucket.name);
    if (!pdf) return Response.json({ error: NOT_UPLOADED }, { status: 404 });

    // Who opened which baby's report (health-record access log).
    await recordAudit(auth.user, "report.open", { label: `Report ${String(data.childCode ?? id.slice(0, 8))}` });

    return new Response(new Uint8Array(pdf), {
      headers: {
        "Content-Type": "application/pdf",
        "Content-Disposition": `inline; filename="screening-report-${id.slice(0, 8)}.pdf"`,
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
      },
    });
  } catch (err) {
    return serverError("api/screenings/[id]/report", err);
  }
}

async function fetchStoredPdf(url: string, bucketName: string): Promise<Buffer | null> {
  try {
    const u = new URL(url);
    if (u.protocol !== "https:" || u.hostname !== "firebasestorage.googleapis.com") return null;
    if (!u.pathname.startsWith(`/v0/b/${bucketName}/o/`)) return null;
    const res = await fetch(u, { cache: "no-store" });
    if (!res.ok) return null;
    const buf = Buffer.from(await res.arrayBuffer());
    return isPdf(buf) ? buf : null;
  } catch {
    return null;
  }
}
