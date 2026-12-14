"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useState } from "react";
import { Baby, CalendarCheck, FileBarChart, FileText, History, Hospital, House, LogOut, Menu, Smartphone, UserCog, UserX, Users, X } from "lucide-react";
import { cn } from "@/lib/utils";
import { useAuth } from "@/components/auth-provider";
import { LogoMark } from "@/components/logo";
import { isAdminOnlyPath } from "@/lib/staff";

const groups = [
  {
    label: "Daily work",
    items: [
      { href: "/", icon: House, label: "Home", hint: "What needs attention today" },
      { href: "/children", icon: Baby, label: "Babies", hint: "Find a baby and open their record" },
      { href: "/screenings", icon: FileText, label: "Screening reports", hint: "Every screening with its PDF report" },
      { href: "/referrals", icon: Hospital, label: "Hospital referrals", hint: "Babies sent for a hospital hearing test" },
      { href: "/followups", icon: CalendarCheck, label: "Home visits", hint: "Visits by ASHA workers" },
    ],
  },
  {
    label: "Management",
    items: [
      { href: "/asha-workers", icon: Users, label: "ASHA workers", hint: "Accounts, PINs and work done" },
      { href: "/reports", icon: FileBarChart, label: "Monthly report", hint: "Programme figures, PDF and CSV" },
      { href: "/account-deletion", icon: UserX, label: "Account deletion", hint: "Parents who asked for their data to be deleted" },
      { href: "/activity", icon: History, label: "Activity log", hint: "Who changed accounts or opened reports" },
      { href: "/app-updates", icon: Smartphone, label: "App updates", hint: "Ask phones with an old version to update" },
      { href: "/dashboard-users", icon: UserCog, label: "Dashboard users", hint: "Read-only access for doctors and officials" },
    ],
  },
];

function Brand() {
  return (
    <div className="flex items-center gap-3">
      <LogoMark className="h-10 w-10 shrink-0 rounded-xl shadow-sm" />
      <div className="leading-tight">
        <p className="text-base font-bold text-ink">Baalshravya</p>
        <p className="text-xs font-medium text-slate-500">Infant hearing programme</p>
      </div>
    </div>
  );
}

function NavLinks({ onNavigate }: { onNavigate?: () => void }) {
  const pathname = usePathname();
  const { role } = useAuth();
  // Read-only viewers do not see the administrators' pages.
  const visible = groups
    .map((g) => ({ ...g, items: g.items.filter((i) => role === "admin" || !isAdminOnlyPath(i.href)) }))
    .filter((g) => g.items.length > 0);
  return (
    <nav className="flex-1 space-y-5 overflow-y-auto px-3 py-4" aria-label="Main">
      {visible.map((g) => (
        <div key={g.label}>
          <p className="px-3 pb-1.5 text-xs font-semibold uppercase tracking-wide text-slate-500">{g.label}</p>
          <div className="space-y-0.5">
            {g.items.map(({ href, icon: Icon, label, hint }) => {
              const active = pathname === href || (href !== "/" && pathname.startsWith(href));
              return (
                <Link
                  key={href}
                  href={href}
                  onClick={onNavigate}
                  aria-current={active ? "page" : undefined}
                  title={hint}
                  className={cn(
                    "flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium transition-colors",
                    active ? "bg-brand-600 text-white shadow-sm" : "text-slate-700 hover:bg-brand-50 hover:text-brand-800",
                  )}
                >
                  <Icon className={cn("h-[18px] w-[18px] shrink-0", active ? "text-white" : "text-slate-500")} aria-hidden />
                  {label}
                </Link>
              );
            })}
          </div>
        </div>
      ))}
    </nav>
  );
}

function UserBox() {
  const { user, signOutNow, role, district } = useAuth();
  return (
    <div className="border-t border-line p-3">
      <div className="flex items-center gap-3 px-2 py-2">
        <div className="flex h-9 w-9 items-center justify-center rounded-full bg-care-600 text-sm font-bold uppercase text-white">
          {user?.email?.[0] ?? "A"}
        </div>
        <div className="min-w-0 flex-1">
          <p className="truncate text-sm font-semibold text-ink" title={user?.email ?? ""}>
            {user?.email ?? "Administrator"}
          </p>
          <p className="text-xs text-slate-500">
            {role === "viewer" ? `Read-only${district ? ` · ${district}` : ""}` : "Programme administrator"}
          </p>
        </div>
      </div>
      <button
        type="button"
        onClick={signOutNow}
        className="mt-1 flex w-full items-center gap-2 rounded-lg px-3 py-2 text-sm font-medium text-slate-700 hover:bg-rose-50 hover:text-rose-700"
      >
        <LogOut className="h-4 w-4" aria-hidden /> Sign out
      </button>
    </div>
  );
}

/** Desktop sidebar + mobile top bar with a slide-in menu. */
export default function Sidebar() {
  const [open, setOpen] = useState(false);
  const pathname = usePathname();

  // Close the mobile menu after navigation and on Escape.
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open]);

  return (
    <>
      {/* Desktop */}
      <aside className="no-print fixed inset-y-0 left-0 z-30 hidden w-64 flex-col border-r border-line bg-white lg:flex">
        <div className="border-b border-line px-5 py-4">
          <Brand />
        </div>
        <NavLinks />
        <UserBox />
      </aside>

      {/* Mobile top bar */}
      <header className="no-print sticky top-0 z-30 flex items-center justify-between border-b border-line bg-white px-4 py-3 lg:hidden">
        <Brand />
        <button
          type="button"
          onClick={() => setOpen(true)}
          aria-label="Open menu"
          aria-expanded={open}
          className="rounded-lg p-2 text-slate-700 hover:bg-slate-100"
        >
          <Menu className="h-6 w-6" />
        </button>
      </header>

      {open && (
        <div className="fixed inset-0 z-40 lg:hidden" key={pathname}>
          <div className="absolute inset-0 bg-slate-900/40" onClick={() => setOpen(false)} />
          <aside className="absolute inset-y-0 left-0 flex w-72 max-w-[85vw] flex-col bg-white shadow-xl">
            <div className="flex items-center justify-between border-b border-line px-5 py-4">
              <Brand />
              <button type="button" onClick={() => setOpen(false)} aria-label="Close menu" className="rounded-lg p-1.5 hover:bg-slate-100">
                <X className="h-5 w-5" />
              </button>
            </div>
            <NavLinks onNavigate={() => setOpen(false)} />
            <UserBox />
          </aside>
        </div>
      )}
    </>
  );
}
