"use client";

import { useState } from "react";
import { sendPasswordResetEmail, signInWithEmailAndPassword } from "firebase/auth";
import { Eye, EyeOff, Loader2, Lock, Mail, ShieldCheck } from "lucide-react";
import { auth } from "@/lib/firebase";
import { inputClass } from "@/components/ui";
import { useAuth } from "@/components/auth-provider";
import { LogoMark } from "@/components/logo";
import { cn } from "@/lib/utils";

function friendlyError(code: string): string {
  switch (code) {
    case "auth/invalid-credential":
    case "auth/wrong-password":
    case "auth/user-not-found":
    case "auth/invalid-email":
      return "The e-mail or password is incorrect.";
    case "auth/too-many-requests":
      return "Too many attempts. Please wait a few minutes and try again.";
    case "auth/network-request-failed":
      return "No internet connection. Please check the network and try again.";
    case "auth/user-disabled":
      return "This account has been disabled.";
    default:
      return "Sign-in failed. Please try again.";
  }
}

export default function LoginPage() {
  const { idleSignedOut } = useAuth();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [show, setShow] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [info, setInfo] = useState("");

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);
    setError("");
    setInfo("");
    try {
      await signInWithEmailAndPassword(auth, email.trim(), password);
      // The auth guard checks administrator access and opens the dashboard.
    } catch (err) {
      setError(friendlyError((err as { code?: string }).code ?? ""));
      setLoading(false);
    }
  };

  const handleReset = async () => {
    setError("");
    setInfo("");
    if (!/^\S+@\S+\.\S+$/.test(email.trim())) {
      setError("Enter your e-mail address above first.");
      return;
    }
    try {
      await sendPasswordResetEmail(auth, email.trim());
      setInfo(`If ${email.trim()} has an account, a password reset link has been sent.`);
    } catch (err) {
      setError(friendlyError((err as { code?: string }).code ?? ""));
    }
  };

  return (
    <div className="flex min-h-screen bg-canvas">
      {/* Left: programme panel (desktop) */}
      <div className="hidden w-1/2 flex-col justify-between bg-gradient-to-br from-brand-700 to-care-700 p-12 text-white lg:flex">
        <div className="flex items-center gap-3">
          <LogoMark className="h-12 w-12 rounded-xl shadow-md ring-1 ring-white/30" />
          <span className="text-lg font-bold">Baalshravya</span>
        </div>
        <div>
          <h2 className="text-3xl font-bold leading-tight">Early hearing screening for every newborn</h2>
          <p className="mt-3 max-w-md text-white/85">
            Track screening coverage, referrals and follow-up visits across the programme — and make sure no baby misses
            the 1-3-6 goals.
          </p>
          <ul className="mt-6 space-y-2 text-sm text-white/90">
            <li>• Screen by 1 month</li>
            <li>• Diagnose by 3 months</li>
            <li>• Start support by 6 months</li>
          </ul>
        </div>
        <p className="text-xs text-white/70">For authorised programme staff only.</p>
      </div>

      {/* Right: form */}
      <div className="flex flex-1 items-center justify-center p-4">
        <div className="w-full max-w-sm">
          <div className="mb-8">
            <h1 className="text-2xl font-bold text-ink">Sign in</h1>
            <p className="mt-1 text-sm text-slate-600">Baalshravya programme dashboard</p>
          </div>

          <form onSubmit={handleLogin} className="space-y-4" noValidate>
            {idleSignedOut && !error && (
              <div role="status" className="rounded-lg border border-amber-200 bg-amber-50 p-3 text-sm text-amber-900">
                You were signed out because the dashboard was not used for 30 minutes. This protects babies&apos;
                health records on shared computers. Please sign in again.
              </div>
            )}
            {error && (
              <div role="alert" className="rounded-lg border border-rose-200 bg-rose-50 p-3 text-sm text-rose-800">
                {error}
              </div>
            )}
            {info && (
              <div role="status" className="rounded-lg border border-emerald-200 bg-emerald-50 p-3 text-sm text-emerald-800">
                {info}
              </div>
            )}

            <label className="block space-y-1.5">
              <span className="text-sm font-medium text-slate-700">E-mail address</span>
              <div className="relative">
                <Mail className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" aria-hidden />
                <input
                  type="email"
                  autoComplete="username"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className={cn(inputClass, "h-11 pl-9")}
                  placeholder="name@health.gov.in"
                  required
                />
              </div>
            </label>

            <label className="block space-y-1.5">
              <span className="text-sm font-medium text-slate-700">Password</span>
              <div className="relative">
                <Lock className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" aria-hidden />
                <input
                  type={show ? "text" : "password"}
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className={cn(inputClass, "h-11 pl-9 pr-10")}
                  required
                />
                <button
                  type="button"
                  onClick={() => setShow((s) => !s)}
                  aria-label={show ? "Hide password" : "Show password"}
                  className="absolute right-2 top-1/2 -translate-y-1/2 rounded p-1.5 text-slate-500 hover:text-slate-800"
                >
                  {show ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
            </label>

            <div className="flex justify-end">
              <button type="button" onClick={handleReset} className="text-sm font-medium text-brand-700 hover:underline">
                Forgot password?
              </button>
            </div>

            <button
              type="submit"
              disabled={loading || !email || !password}
              className="flex h-11 w-full items-center justify-center gap-2 rounded-lg bg-brand-600 text-sm font-semibold text-white shadow-sm hover:bg-brand-700 disabled:cursor-not-allowed disabled:opacity-60"
            >
              {loading && <Loader2 className="h-4 w-4 animate-spin" aria-hidden />}
              {loading ? "Signing in…" : "Sign in"}
            </button>
          </form>

          <p className="mt-8 flex items-center gap-2 text-xs text-slate-500">
            <ShieldCheck className="h-4 w-4 text-care-600" aria-hidden />
            Access is limited to programme administrators. Patient information is confidential.
          </p>
        </div>
      </div>
    </div>
  );
}
