"use client";

import { useEffect, useRef } from "react";
import { IDLE_LIMIT_MS, isIdleExpired, markActivity, readActivity } from "@/lib/idle";

// Capture phase, so scrolling inside tables and dialogs also counts.
const EVENTS = ["pointerdown", "pointermove", "keydown", "wheel", "scroll", "touchstart"] as const;
const WRITE_EVERY_MS = 15_000;
const CHECK_EVERY_MS = 30_000;

/**
 * While `active`, records activity (shared by all dashboard tabs) and calls
 * `onIdle` once nobody has used any tab for `limitMs` — also right away when
 * a sleeping laptop wakes up and the tab becomes visible again.
 */
export function useIdleSignOut(active: boolean, onIdle: () => void, limitMs = IDLE_LIMIT_MS) {
  const onIdleRef = useRef(onIdle);
  useEffect(() => {
    onIdleRef.current = onIdle;
  }, [onIdle]);

  useEffect(() => {
    if (!active) return;
    let lastWrite = 0;
    const touch = () => {
      const now = Date.now();
      if (now - lastWrite >= WRITE_EVERY_MS) {
        lastWrite = now;
        markActivity(now);
      }
    };
    const check = () => {
      if (isIdleExpired(readActivity(), Date.now(), limitMs)) onIdleRef.current();
    };
    const onVisible = () => {
      if (document.visibilityState === "visible") check();
    };

    touch();
    for (const e of EVENTS) window.addEventListener(e, touch, { passive: true, capture: true });
    document.addEventListener("visibilitychange", onVisible);
    const timer = window.setInterval(check, CHECK_EVERY_MS);
    return () => {
      for (const e of EVENTS) window.removeEventListener(e, touch, { capture: true });
      document.removeEventListener("visibilitychange", onVisible);
      window.clearInterval(timer);
    };
  }, [active, limitMs]);
}
