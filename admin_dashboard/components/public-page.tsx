import Link from "next/link";
import { LogoMark } from "@/components/logo";

/** Team contact for the public pages, from the SUPPORT_EMAIL setting (read at build time). */
export function supportEmail(): string | null {
  const v = (process.env.SUPPORT_EMAIL ?? "").trim();
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v) ? v : null;
}

/** Layout for pages anyone can open without signing in (privacy policy, account deletion). */
export function PublicPage({ title, updated, children }: { title: string; updated?: string; children: React.ReactNode }) {
  return (
    <div className="min-h-screen bg-canvas">
      <header className="border-b border-line bg-white">
        <div className="mx-auto flex max-w-3xl items-center gap-3 px-4 py-4">
          <LogoMark className="h-10 w-10 shrink-0 rounded-xl shadow-sm" />
          <div className="leading-tight">
            <p className="font-bold text-ink">Baalshravya</p>
            <p className="text-xs font-medium text-slate-500">Early infant hearing screening</p>
          </div>
        </div>
      </header>
      <main className="mx-auto max-w-3xl px-4 py-8">
        <h1 className="text-2xl font-bold tracking-tight text-ink">{title}</h1>
        {updated && <p className="mt-1 text-sm text-slate-500">Last updated: {updated}</p>}
        <div className="mt-6 space-y-7 text-[15px] leading-relaxed text-slate-700">{children}</div>
      </main>
      <footer className="mx-auto flex max-w-3xl flex-wrap gap-x-4 gap-y-1 px-4 pb-10 text-sm text-slate-500">
        <Link href="/privacy" className="hover:text-brand-700 hover:underline">
          Privacy policy
        </Link>
        <Link href="/delete-account" className="hover:text-brand-700 hover:underline">
          Delete your account
        </Link>
      </footer>
    </div>
  );
}

export function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="space-y-2">
      <h2 className="text-lg font-semibold text-ink">{title}</h2>
      {children}
    </section>
  );
}

export function List({ children }: { children: React.ReactNode }) {
  return <ul className="list-disc space-y-1.5 pl-5">{children}</ul>;
}

/** "E-mail x" or, when no team address is configured, the in-person route. */
export function ContactLine() {
  const email = supportEmail();
  return email ? (
    <p>
      E-mail the Baalshravya team at{" "}
      <a href={`mailto:${email}`} className="font-semibold text-brand-700 underline">
        {email}
      </a>
      .
    </p>
  ) : (
    <p>Ask your ASHA worker or the health centre that registered your baby to pass your request to the Baalshravya team.</p>
  );
}
