"use client";

import { useCallback, useEffect, useState } from "react";
import { authFetch } from "@/lib/auth-fetch";

interface ApiState<T> {
  data: T | null;
  error: string | null;
  /** Which request (path + reload counter) the data/error belongs to. */
  key: string | null;
}

/**
 * Loads JSON from an admin API route with the signed-in user's token.
 * `loading` is derived (true until the current request has answered), so no
 * state is set synchronously inside the effect.
 */
export function useApi<T>(path: string | null) {
  const [counter, setCounter] = useState(0);
  const [state, setState] = useState<ApiState<T>>({ data: null, error: null, key: null });
  const requestKey = path ? `${path}#${counter}` : null;

  useEffect(() => {
    if (!path || !requestKey) return;
    let cancelled = false;
    authFetch(path)
      .then(async (res) => {
        const body = await res.json().catch(() => ({}));
        if (!res.ok) {
          throw new Error(
            res.status === 403
              ? "This account does not have administrator access."
              : (body as { error?: string }).error ?? `Request failed (${res.status})`,
          );
        }
        return body as T;
      })
      .then((data) => {
        if (!cancelled) setState({ data, error: null, key: requestKey });
      })
      .catch((e: unknown) => {
        if (!cancelled) {
          setState((s) => ({
            data: s.data,
            error: e instanceof Error ? e.message : "Could not load data",
            key: requestKey,
          }));
        }
      });
    return () => {
      cancelled = true;
    };
  }, [path, requestKey]);

  const reload = useCallback(() => setCounter((c) => c + 1), []);

  return {
    data: state.data,
    error: state.key === requestKey ? state.error : null,
    loading: path != null && state.key !== requestKey,
    reload,
  };
}

/** Sends a JSON request (POST / PATCH) and returns the parsed body or throws. */
export async function sendJson<T = unknown>(
  path: string,
  method: "POST" | "PATCH" | "DELETE",
  body?: unknown,
): Promise<T> {
  const res = await authFetch(
    path,
    body === undefined
      ? { method }
      : { method, headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) },
  );
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error((data as { error?: string }).error ?? `Request failed (${res.status})`);
  return data as T;
}
