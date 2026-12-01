"use client";

import { useRef } from "react";
import { Download, Play } from "lucide-react";
import { Modal } from "@/components/ui";
import { cn } from "@/lib/utils";
import type { BoaTrial } from "@/lib/types";

export type VideoTarget = { url: string; title?: string; trials?: BoaTrial[]; startMs?: number };

export function fmtMs(ms?: number | null) {
  if (ms == null) return "—";
  const s = Math.floor(ms / 1000);
  return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
}

export function observerLabel(r: string) {
  return r === "y" ? "Response" : r === "n" ? "No response" : "Unsure";
}

/** The recorded answer, marked when the app recorded the camera's answer by itself. */
export function answerLabel(t: BoaTrial) {
  return `${observerLabel(t.r)}${t.by === "a" ? " (automatic)" : ""}`;
}

/** Level and sound: the warble tone, or the "ba ba ba" voice played after no reaction to it. */
export function soundLabel(t: BoaTrial) {
  return t.c ? "Silent check" : `${t.db} dB${t.st === "v" ? " · voice" : ""}`;
}

export function aiLabel(t: BoaTrial) {
  if (!t.aiv) return t.det && t.det !== "none" ? t.det : "—";
  if (t.aiv === "u") return "Inconclusive";
  if (t.aiv === "n") return "No response";
  const type: Record<string, string> = {
    startle: "Startle",
    bodyMovement: "Movement",
    stilling: "Stilling",
    eyeOpening: "Eye opening",
  };
  return type[t.det] ?? "Response";
}

/** The person's answer differs from the AI's. (An automatic answer IS the AI's.) */
export function disagrees(t: BoaTrial) {
  if (t.by === "a") return false;
  return !!t.aiv && t.aiv !== "u" && t.r !== "u" && (t.aiv === "y") !== (t.r === "y");
}

/** BOA session video with one-tap jumps to every stimulus. */
export default function VideoModal({ target, onClose }: { target: VideoTarget; onClose: () => void }) {
  const ref = useRef<HTMLVideoElement>(null);
  const { url, trials = [], startMs } = target;

  const seek = (ms: number) => {
    const v = ref.current;
    if (!v) return;
    // Start 1 s early so the pre-stimulus baseline is visible.
    v.currentTime = Math.max(0, ms / 1000 - 1);
    void v.play();
  };

  const markers = trials.map((t, i) => ({ t, i })).filter(({ t }) => t.vt != null);

  return (
    <Modal
      title={target.title ?? "BOA session recording"}
      onClose={onClose}
      wide
      footer={
        <a
          href={url}
          target="_blank"
          rel="noreferrer"
          className="inline-flex h-10 items-center gap-2 rounded-lg border border-line px-4 text-sm font-semibold text-slate-700 hover:bg-slate-50"
        >
          <Download className="h-4 w-4" aria-hidden /> Download video
        </a>
      }
    >
      <video
        ref={ref}
        src={url}
        controls
        autoPlay
        onLoadedMetadata={() => startMs != null && seek(startMs)}
        className="max-h-[55vh] w-full rounded-lg bg-slate-900"
      />
      {markers.length > 0 && (
        <div className="mt-4">
          <p className="mb-2 text-sm font-semibold text-ink">Jump to a sound (starts 1 second before)</p>
          <div className="flex flex-wrap gap-2">
            {markers.map(({ t, i }) => (
              <button
                key={i}
                type="button"
                onClick={() => seek(t.vt!)}
                className={cn(
                  "inline-flex items-center gap-1.5 rounded-lg border px-3 py-2 text-left text-xs font-medium",
                  disagrees(t)
                    ? "border-amber-300 bg-amber-50 text-amber-900"
                    : "border-line bg-white text-slate-700 hover:border-brand-200 hover:bg-brand-50",
                )}
                title={disagrees(t) ? "The person's answer and the AI disagree — please review" : undefined}
              >
                <Play className="h-3 w-3" aria-hidden />
                <span className="font-mono">{fmtMs(t.vt)}</span> · {soundLabel(t)} · Answer: {answerLabel(t)} · AI:{" "}
                {aiLabel(t)}
              </button>
            ))}
          </div>
          <p className="mt-2 text-xs text-slate-500">
            Amber markers: the person changed the AI&apos;s answer — review these first.
          </p>
        </div>
      )}
    </Modal>
  );
}
