"use client";

import { createContext, useContext, useEffect, useState } from "react";
import { onAuthStateChanged, signOut, type User } from "firebase/auth";
import { usePathname, useRouter } from "next/navigation";
import { Loader2, LogOut, ShieldAlert } from "lucide-react";
import { auth } from "@/lib/firebase";
import { authFetch } from "@/lib/auth-fetch";

type Access = "checking" | "signedOut" | "allowed" | "denied" | "error";

interface AuthContextType {
  user: User | null;
  signOutNow: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType>({ user: null, signOutNow: async () => {} });

export const useAuth = () => useContext(AuthContext);

/**
 * Guards the dashboard: signed-out users go to /login, and signed-in
 * accounts must pass the server's administrator check (ADMIN_EMAILS or the
 * `admin` custom claim). Parent / ASHA accounts are shown a clear message
 * instead of empty pages full of errors.
 */
export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [access, setAccess] = useState<Access>("checking");
  const router = useRouter();
  const pathname = usePathname();
  const onLogin = pathname === "/login";

  useEffect(() => {
    return onAuthStateChanged(auth, (u) => {
      setUser(u);
      if (!u) {
        setAccess("signedOut");
        return;
      }
      setAccess("checking");
      authFetch("/api/me")
        .then((res) => setAccess(res.ok ? "allowed" : res.status === 401 || res.status === 403 ? "denied" : "error"))
        .catch(() => setAccess("error"));
    });
  }, []);

  useEffect(() => {
    if (access === "signedOut" && !onLogin) router.replace("/login");
    if (access === "allowed" && onLogin) router.replace("/");
  }, [access, onLogin, router]);

  const signOutNow = async () => {
    await signOut(auth);
    router.replace("/login");
  };

  if (onLogin && (access === "signedOut" || access === "denied" || access === "error")) {
    return (
      <AuthContext.Provider value={{ user, signOutNow }}>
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

  return <AuthContext.Provider value={{ user, signOutNow }}>{children}</AuthContext.Provider>;
}

function AccessProblem({ access, email, onSignOut }: { access: Access; email: string; onSignOut: () => void }) {
  return (
    <div className="flex min-h-screen items-center justify-center bg-canvas p-4">
      <div className="w-full max-w-md rounded-2xl border border-line bg-white p-8 text-center shadow-sm">
        <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-full bg-rose-50 text-rose-700">
          <ShieldAlert className="h-6 w-6" aria-hidden />
        </div>
        <h1 className="text-xl font-bold text-ink">
          {access === "denied" ? "No administrator access" : "Could not verify your access"}
        </h1>
        <p className="mt-2 text-sm text-slate-600">
          {access === "denied" ? (
            <>
              <span className="font-medium">{email}</span> is not an administrator account. Parent and ASHA accounts use
              the mobile app. Ask the programme administrator to add your e-mail to the admin list.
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
