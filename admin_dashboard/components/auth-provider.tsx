"use client";

import { createContext, useCallback, useContext, useEffect, useState } from "react";
import { onAuthStateChanged, signOut, type User } from "firebase/auth";
import { usePathname, useRouter } from "next/navigation";
import { Loader2, LogOut, ShieldAlert } from "lucide-react";
import { auth } from "@/lib/firebase";
import { authFetch } from "@/lib/auth-fetch";
import { clearActivity, isIdleExpired, markActivity, readActivity } from "@/lib/idle";
import { useIdleSignOut } from "@/lib/use-idle-sign-out";
import type { StaffRole } from "@/lib/staff";

type Access = "checking" | "signedOut" | "allowed" | "denied" | "error";

interface AuthContextType {
  user: User | null;
  signOutNow: () => Promise<void>;
  /** The last sign-out happened because nobody used the dashboard for a while. */
  idleSignedOut: boolean;
  /** "admin" changes things; "viewer" (doctor, district official) only reads. The server enforces it. */
  role: StaffRole | null;
  /** A viewer limited to one district; null = all districts. */
  district: string | null;
}

const AuthContext = createContext<AuthContextType>({
  user: null,
  signOutNow: async () => {},
  idleSignedOut: false,
  role: null,
  district: null,
});

export const useAuth = () => useContext(AuthContext);

/** Pages anyone can open without signing in (needed by the Play Store listing). */
export const PUBLIC_PATHS = ["/privacy", "/delete-account"];

/** True when the signed-in user may change things (not a read-only viewer). */
export const useIsAdmin = () => useContext(AuthContext).role === "admin";

/**
 * Guards the dashboard: signed-out users go to /login, and signed-in
 * accounts must pass the server's check — administrators (ADMIN_EMAILS or
 * the `admin` custom claim) or read-only viewers (`viewer` claim, see
 * lib/staff.ts). Parent / ASHA accounts are shown a clear message instead of
 * empty pages full of errors. After 30 minutes without activity the user is
 * signed out (see lib/idle.ts).
 */
export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [access, setAccess] = useState<Access>("checking");
  const [idleSignedOut, setIdleSignedOut] = useState(false);
  const [role, setRole] = useState<StaffRole | null>(null);
  const [district, setDistrict] = useState<string | null>(null);
  const router = useRouter();
  const pathname = usePathname();
  const onLogin = pathname === "/login";
  const isPublic = PUBLIC_PATHS.includes(pathname);

  useEffect(() => {
    return onAuthStateChanged(auth, (u) => {
      if (u && isIdleExpired(readActivity(), Date.now())) {
        // Still signed in on this browser, but nobody has used the dashboard
        // for too long (e.g. the browser was closed and opened again later).
        clearActivity();
        setIdleSignedOut(true);
        void signOut(auth); // calls this listener again with no user
        return;
      }
      setUser(u);
      setRole(null);
      setDistrict(null);
      if (!u) {
        clearActivity();
        setAccess("signedOut");
        return;
      }
      markActivity();
      setIdleSignedOut(false);
      setAccess("checking");
      authFetch("/api/me")
        .then(async (res) => {
          if (!res.ok) {
            setAccess(res.status === 401 || res.status === 403 ? "denied" : "error");
            return;
          }
          const me = (await res.json()) as { role?: unknown; district?: unknown };
          setRole(me.role === "admin" ? "admin" : "viewer");
          setDistrict(typeof me.district === "string" ? me.district : null);
          setAccess("allowed");
        })
        .catch(() => setAccess("error"));
    });
  }, []);

  useEffect(() => {
    if (isPublic) return;
    if (access === "signedOut" && !onLogin) router.replace("/login");
    if (access === "allowed" && onLogin) router.replace("/");
  }, [access, onLogin, isPublic, router]);

  const signOutForIdle = useCallback(() => {
    clearActivity();
    setIdleSignedOut(true);
    void signOut(auth);
  }, []);
  useIdleSignOut(access === "allowed" && !isPublic, signOutForIdle);

  const signOutNow = async () => {
    clearActivity();
    setIdleSignedOut(false);
    await signOut(auth);
    router.replace("/login");
  };

  if (isPublic) {
    return <AuthContext.Provider value={{ user, signOutNow, idleSignedOut, role, district }}>{children}</AuthContext.Provider>;
  }

  if (onLogin && (access === "signedOut" || access === "denied" || access === "error")) {
    return (
      <AuthContext.Provider value={{ user, signOutNow, idleSignedOut, role, district }}>
        {access !== "signedOut" && <AccessProblem access={access} email={user?.email ?? ""} onSignOut={signOutNow} />}
        {access === "signedOut" && children}
      </AuthContext.Provider>
    );
  }

  if (access === "denied" || access === "error") {
    return <AccessProblem access={access} email={user?.email ?? ""} onSignOut={signOutNow} />;
  }

  if (access !== "allowed" || onLogin) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-canvas">
        <div className="flex items-center gap-3 text-slate-600">
          <Loader2 className="h-5 w-5 animate-spin text-brand-600" aria-hidden />
          <span className="text-sm font-medium">Checking your access…</span>
        </div>
      </div>
    );
  }

  return <AuthContext.Provider value={{ user, signOutNow, idleSignedOut, role, district }}>{children}</AuthContext.Provider>;
}

function AccessProblem({ access, email, onSignOut }: { access: Access; email: string; onSignOut: () => void }) {
  return (
    <div className="flex min-h-screen items-center justify-center bg-canvas p-4">
      <div className="w-full max-w-md rounded-2xl border border-line bg-white p-8 text-center shadow-sm">
        <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-full bg-rose-50 text-rose-700">
          <ShieldAlert className="h-6 w-6" aria-hidden />
        </div>
        <h1 className="text-xl font-bold text-ink">
          {access === "denied" ? "No access to the dashboard" : "Could not verify your access"}
        </h1>
        <p className="mt-2 text-sm text-slate-600">
          {access === "denied" ? (
            <>
              <span className="font-medium">{email}</span> has no access to the dashboard. Parent and ASHA accounts use
              the mobile app. Ask the programme administrator to give your e-mail access.
            </>
          ) : (
            "The server could not be reached. Check the internet connection and the dashboard configuration, then try again."
          )}
        </p>
        <button
          type="button"
          onClick={onSignOut}
          className="mt-6 inline-flex h-10 items-center gap-2 rounded-lg border border-line px-4 text-sm font-semibold text-slate-700 hover:bg-slate-50"
        >
          <LogOut className="h-4 w-4" aria-hidden /> Sign out
        </button>
      </div>
    </div>
  );
}
