import { auth } from "@/lib/firebase";

/**
 * fetch() wrapper that attaches the signed-in admin's Firebase ID token so
 * the API routes can verify the caller server-side (see lib/require-admin.ts).
 */
export async function authFetch(input: string, init: RequestInit = {}): Promise<Response> {
  const token = await auth.currentUser?.getIdToken();
  const headers = new Headers(init.headers);
  if (token) headers.set("Authorization", `Bearer ${token}`);
  return fetch(input, { ...init, headers });
}
