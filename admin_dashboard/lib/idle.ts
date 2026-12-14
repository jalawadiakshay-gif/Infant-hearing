/**
 * Automatic sign-out after a period without activity.
 *
 * The dashboard is often used on shared computers at health centres, and
 * Firebase keeps a browser signed in indefinitely. After IDLE_LIMIT_MS
 * without a click, key press or scroll in ANY tab of the dashboard, the admin
 * is signed out (also when the browser was closed and opened again later).
 * The last activity time is shared between tabs through localStorage.
 */

export const IDLE_LIMIT_MS = 30 * 60 * 1000;

export const ACTIVITY_KEY = "baalshravya.lastActivity";

/** Last activity time stored by the browser, or null if missing / unreadable. */
export function parseActivity(raw: string | null | undefined): number | null {
  if (raw == null || raw.trim() === "") return null;
  const n = Number(raw);
  return Number.isFinite(n) && n > 0 ? n : null;
}

/**
 * True when the last activity is at least `limitMs` old. An unknown time is
 * never idle (a first visit must not sign anyone out), and a time in the
 * future (clock changed) counts as recent activity.
 */
export function isIdleExpired(lastActivity: number | null, now: number, limitMs = IDLE_LIMIT_MS): boolean {
  if (lastActivity == null) return false;
  return now - lastActivity >= limitMs;
}

// ── Browser storage (no-ops where localStorage is unavailable) ──────────────

function storage(): Storage | null {
  try {
    return typeof window === "undefined" ? null : window.localStorage;
  } catch {
    return null; // blocked by browser privacy settings
  }
}

export function readActivity(): number | null {
  return parseActivity(storage()?.getItem(ACTIVITY_KEY));
}

export function markActivity(now = Date.now()): void {
  try {
    storage()?.setItem(ACTIVITY_KEY, String(now));
  } catch {
    // Storage full or blocked: idle sign-out then works per tab only.
  }
}

export function clearActivity(): void {
  try {
    storage()?.removeItem(ACTIVITY_KEY);
  } catch {
    // ignore
  }
}
