"use client";

import { useEffect, useRef, useState } from "react";
import { Clock, Download, ExternalLink, FileText, Loader2, Printer, RefreshCw } from "lucide-react";
import { Button, ErrorNotice, Modal } from "@/components/ui";
import { authFetch } from "@/lib/auth-fetch";
import { TEST_NAME } from "@/lib/labels";
import { reportFileName, reportNumber } from "@/lib/report";
import { formatDateTime } from "@/lib/utils";
import type { ScreeningRow } from "@/lib/types";

export interface ReportTarget {
  screeningId: string;
  childName: string;
  test: string;
  date: string | null;
  reportNo: string;
  fileName: string;
}

type ReportSource = Pick<ScreeningRow, "screeningId" | "type" | "date" | "childName" | "childCode">;

export function reportTarget(s: ReportSource): ReportTarget {
  return {
    screeningId: s.screeningId,
    childName: s.childName ?? "Baby",
    test: TEST_NAME[s.type],
    date: s.date,
    reportNo: reportNumber(s.type, s.screeningId),
    fileName: reportFileName(s),
  };
}

const NOT_UPLOADED_HINT =
  "The app uploads the PDF report automatically as soon as the phone that did the screening is online.";

/** "View report" for a screening, or a note when the PDF has not been uploaded yet. */
export function ReportButton({
  s,
  onOpen,
  small,
  primary,
}: {
  s: ReportSource & Pick<ScreeningRow, "pdfUrl">;
  onOpen: (t: ReportTarget) => void;
  small?: boolean;
  primary?: boolean;
}) {
  if (!s.pdfUrl) {
    return (
      <span className="inline-flex items-center gap-1.5 text-xs text-slate-500" title={NOT_UPLOADED_HINT}>
        <Clock className="h-3.5 w-3.5 shrink-0" aria-hidden /> Report not uploaded yet
      </span>
    );
  }
  return (
    <Button
      variant={primary ? "primary" : "secondary"}
      icon={FileText}
      onClick={(e) => {
        e.stopPropagation();
        onOpen(reportTarget(s));
      }}
      className={small ? "h-8 px-3 text-xs" : undefined}
    >
      View report
    </Button>
  );
}

/** Holds which report is open; render `viewer` once in the page. */
export function useReportViewer() {
  const [target, setTarget] = useState<ReportTarget | null>(null);
  const viewer = target ? <ReportViewer target={target} onClose={() => setTarget(null)} /> : null;
  return { openReport: setTarget, viewer };
}

/** The PDF report exactly as the app made it, loaded through the admin-only API. */
export default function ReportViewer({ target, onClose }: { target: ReportTarget; onClose: () => void }) {
  const [attempt, setAttempt] = useState(0);
  const [result, setResult] = useState<{ key: string; url: string | null; error: string | null }>({
    key: "",
    url: null,
    error: null,
  });
  const frame = useRef<HTMLIFrameElement>(null);
  const key = `${target.screeningId}#${attempt}`;

  useEffect(() => {
    let cancelled = false;
    let objectUrl: string | null = null;
    authFetch(`/api/screenings/${encodeURIComponent(target.screeningId)}/report`)
      .then(async (res) => {
        if (!res.ok) {
          const body = (await res.json().catch(() => ({}))) as { error?: string };
          throw new Error(body.error ?? `The report could not be loaded (error ${res.status}).`);
        }
        const blob = await res.blob();
        if (cancelled) return;
        objectUrl = URL.createObjectURL(blob.type === "application/pdf" ? blob : new Blob([blob], { type: "application/pdf" }));
        setResult({ key, url: objectUrl, error: null });
      })
      .catch((e: unknown) => {
        if (!cancelled) {
          setResult({ key, url: null, error: e instanceof Error ? e.message : "The report could not be loaded." });
        }
      });
    return () => {
      cancelled = true;
      if (objectUrl) URL.revokeObjectURL(objectUrl);
    };
  }, [key, target.screeningId]);

  const ready = result.key === key;
  const url = ready ? result.url : null;
  const error = ready ? result.error : null;

  const print = () => {
    try {
      frame.current?.contentWindow?.focus();
      frame.current?.contentWindow?.print();
    } catch {
      if (url) window.open(url, "_blank", "noopener");
    }
  };

  return (
    <Modal
      title="Screening report"
      onClose={onClose}
      wide
      footer={
        url ? (
          <>
            <Button icon={Printer} onClick={print} className="hidden sm:inline-flex">
              Print
            </Button>
            <a
              href={url}
              target="_blank"
              rel="noopener"
              className="inline-flex h-10 items-center gap-2 rounded-lg border border-line bg-white px-4 text-sm font-semibold text-slate-700 shadow-sm hover:bg-slate-50"
            >
              <ExternalLink className="h-4 w-4" aria-hidden /> Open in new tab
            </a>
            <a
              href={url}
              download={target.fileName}
              className="inline-flex h-10 items-center gap-2 rounded-lg bg-brand-600 px-4 text-sm font-semibold text-white shadow-sm hover:bg-brand-700"
            >
              <Download className="h-4 w-4" aria-hidden /> Download PDF
            </a>
          </>
        ) : undefined
      }
    >
      <div className="mb-3 flex flex-wrap items-baseline gap-x-3 gap-y-1 text-sm">
        <span className="font-semibold text-ink">{target.childName}</span>
        <span className="text-slate-600">{target.test}</span>
        <span className="text-slate-600">{formatDateTime(target.date)}</span>
        <span className="font-mono text-xs text-slate-500">Report {target.reportNo}</span>
      </div>

      {error ? (
        <div className="space-y-3">
          <ErrorNotice message={error} />
          <Button icon={RefreshCw} onClick={() => setAttempt((n) => n + 1)}>
            Try again
          </Button>
        </div>
      ) : (
        <>
          <div className="relative h-[68vh] overflow-hidden rounded-lg border border-line bg-slate-100">
            {!url && (
              <div className="absolute inset-0 flex items-center justify-center gap-2 text-sm text-slate-600">
                <Loader2 className="h-5 w-5 animate-spin text-brand-600" aria-hidden /> Loading the report…
              </div>
            )}
            {url && <iframe ref={frame} src={`${url}#view=FitH`} title={`Screening report of ${target.childName}`} className="h-full w-full" />}
          </div>
          <p className="mt-2 text-xs text-slate-500">
            This is the PDF made by the app at the time of screening. On a phone, use “Open in new tab” or “Download PDF”.
          </p>
        </>
      )}
    </Modal>
  );
}
