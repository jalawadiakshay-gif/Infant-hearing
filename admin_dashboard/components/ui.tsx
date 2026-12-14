"use client";

import Link from "next/link";
import { useEffect, useId, useRef } from "react";
import {
  AlertTriangle,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  CircleHelp,
  Clock,
  Eye,
  Hospital,
  Loader2,
  RefreshCw,
  Search,
  X,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { REFERRAL_OUTCOME_LABELS, REFERRAL_STATUS_LABELS } from "@/lib/analytics";
import { RESULT_HELP } from "@/lib/labels";
import type { ReferralOutcome, ReferralStatus, ResultLevel } from "@/lib/types";

// ── Layout ───────────────────────────────────────────────────────────────────

export function PageHeader({
  title,
  subtitle,
  actions,
  back,
}: {
  title: string;
  subtitle?: React.ReactNode;
  actions?: React.ReactNode;
  back?: { href: string; label: string };
}) {
  return (
    <div className="mb-6">
      {back && (
        <Link
          href={back.href}
          className="no-print mb-2 inline-flex items-center gap-1 text-sm font-medium text-brand-700 hover:underline"
        >
          <ChevronLeft className="h-4 w-4" /> {back.label}
        </Link>
      )}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div className="min-w-0">
          <h1 className="text-2xl font-bold tracking-tight text-ink">{title}</h1>
          {subtitle && <p className="mt-1 text-sm text-slate-600">{subtitle}</p>}
        </div>
        {actions && <div className="no-print flex flex-wrap items-center gap-2">{actions}</div>}
      </div>
    </div>
  );
}

export function Card({
  children,
  className,
  title,
  subtitle,
  actions,
  padded = true,
}: {
  children: React.ReactNode;
  className?: string;
  title?: string;
  subtitle?: string;
  actions?: React.ReactNode;
  padded?: boolean;
}) {
  return (
    <section className={cn("rounded-xl border border-line bg-white shadow-sm", className)}>
      {(title || actions) && (
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-line px-5 py-3.5">
          <div>
            {title && <h2 className="text-base font-semibold text-ink">{title}</h2>}
            {subtitle && <p className="text-xs text-slate-500">{subtitle}</p>}
          </div>
          {actions}
        </div>
      )}
      <div className={cn(padded && "p-5")}>{children}</div>
    </section>
  );
}

// ── Stat tiles ───────────────────────────────────────────────────────────────

type Tone = "brand" | "care" | "pass" | "monitor" | "refer" | "neutral";

const toneStyles: Record<Tone, { icon: string; value: string }> = {
  brand: { icon: "bg-brand-50 text-brand-700", value: "text-ink" },
  care: { icon: "bg-care-50 text-care-700", value: "text-ink" },
  pass: { icon: "bg-emerald-50 text-emerald-700", value: "text-emerald-800" },
  monitor: { icon: "bg-amber-50 text-amber-700", value: "text-amber-800" },
  refer: { icon: "bg-rose-50 text-rose-700", value: "text-rose-800" },
  neutral: { icon: "bg-slate-100 text-slate-600", value: "text-ink" },
};

export function StatCard({
  label,
  value,
  hint,
  icon: Icon,
  tone = "brand",
  href,
  loading,
}: {
  label: string;
  value: React.ReactNode;
  hint?: React.ReactNode;
  icon: React.ElementType;
  tone?: Tone;
  href?: string;
  loading?: boolean;
}) {
  const body = (
    <div
      className={cn(
        "flex h-full items-start gap-4 rounded-xl border border-line bg-white p-4 shadow-sm",
        href && "transition-colors hover:border-brand-200 hover:bg-brand-50/40",
      )}
    >
      <div className={cn("flex h-11 w-11 shrink-0 items-center justify-center rounded-lg", toneStyles[tone].icon)}>
        <Icon className="h-5 w-5" aria-hidden />
      </div>
      <div className="min-w-0">
        <p className="text-sm font-medium text-slate-600">{label}</p>
        {loading ? (
          <div className="mt-1 h-7 w-16 animate-pulse rounded bg-slate-100" />
        ) : (
          <p className={cn("text-2xl font-bold leading-tight", toneStyles[tone].value)}>{value}</p>
        )}
        {hint && <p className="mt-0.5 text-xs text-slate-500">{hint}</p>}
      </div>
    </div>
  );
  return href ? (
    <Link href={href} className="block h-full rounded-xl">
      {body}
    </Link>
  ) : (
    body
  );
}

// ── Badges ───────────────────────────────────────────────────────────────────

const badgeTones: Record<Tone, string> = {
  brand: "bg-brand-50 text-brand-700 border-brand-200",
  care: "bg-care-50 text-care-700 border-care-100",
  pass: "bg-emerald-50 text-emerald-800 border-emerald-200",
  monitor: "bg-amber-50 text-amber-800 border-amber-200",
  refer: "bg-rose-50 text-rose-800 border-rose-200",
  neutral: "bg-slate-100 text-slate-700 border-slate-200",
};

export function Badge({ tone = "neutral", children, className }: { tone?: Tone; children: React.ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1 whitespace-nowrap rounded-md border px-2 py-0.5 text-xs font-semibold",
        badgeTones[tone],
        className,
      )}
    >
      {children}
    </span>
  );
}

export const RESULT_META: Record<ResultLevel, { label: string; tone: Tone; icon: React.ElementType }> = {
  pass: { label: "Pass", tone: "pass", icon: CheckCircle2 },
  monitor: { label: "Monitor", tone: "monitor", icon: Eye },
  refer: { label: "Refer", tone: "refer", icon: Hospital },
  new: { label: "Not screened", tone: "neutral", icon: Clock },
};

/** Screening result: icon + word + colour (never colour alone). */
export function ResultBadge({ result, className }: { result: ResultLevel; className?: string }) {
  const meta = RESULT_META[result] ?? RESULT_META.new;
  const Icon = meta.icon;
  return (
    <Badge tone={meta.tone} className={className}>
      <Icon className="h-3.5 w-3.5" aria-hidden />
      {meta.label}
    </Badge>
  );
}

/** Expandable explanation of the four results, in plain words. */
export function ResultLegend({ className }: { className?: string }) {
  return (
    <details className={cn("rounded-xl border border-line bg-white px-4 py-3 text-sm shadow-sm", className)}>
      <summary className="flex cursor-pointer list-none items-center gap-2 font-medium text-brand-700 [&::-webkit-details-marker]:hidden">
        <CircleHelp className="h-4 w-4" aria-hidden /> What do the results mean?
      </summary>
      <dl className="mt-3 grid gap-3 sm:grid-cols-2">
        {(["refer", "monitor", "pass", "new"] as ResultLevel[]).map((r) => (
          <div key={r} className="flex items-start gap-3">
            <dt className="w-28 shrink-0">
              <ResultBadge result={r} />
            </dt>
            <dd className="text-slate-700">
              {RESULT_HELP[r].meaning} <span className="text-slate-500">{RESULT_HELP[r].next}</span>
            </dd>
          </div>
        ))}
      </dl>
    </details>
  );
}

export function ReferralStatusBadge({ status }: { status: ReferralStatus }) {
  const tone: Tone =
    status === "resolved" ? "pass" : status === "pending" ? "refer" : status === "scheduled" ? "brand" : "care";
  return <Badge tone={tone}>{REFERRAL_STATUS_LABELS[status] ?? status}</Badge>;
}

export function OutcomeBadge({ outcome }: { outcome: ReferralOutcome | null }) {
  if (!outcome) return <span className="text-xs text-slate-500">No result yet</span>;
  const tone: Tone = outcome === "hearing_loss" ? "refer" : outcome === "normal" ? "pass" : "monitor";
  return <Badge tone={tone}>{REFERRAL_OUTCOME_LABELS[outcome]}</Badge>;
}

// ── Inputs ───────────────────────────────────────────────────────────────────

export function SearchInput({
  value,
  onChange,
  placeholder,
  className,
  id,
}: {
  value: string;
  onChange: (v: string) => void;
  placeholder: string;
  className?: string;
  id?: string;
}) {
  return (
    <div className={cn("relative", className)}>
      <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" aria-hidden />
      <input
        id={id}
        type="search"
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder={placeholder}
        aria-label={placeholder}
        className="h-10 w-full rounded-lg border border-line bg-white pl-9 pr-9 text-sm text-ink placeholder-slate-400 shadow-sm focus:border-brand-500 focus:outline-none focus:ring-2 focus:ring-brand-100"
      />
      {value && (
        <button
          type="button"
          onClick={() => onChange("")}
          aria-label="Clear search"
          className="absolute right-2 top-1/2 -translate-y-1/2 rounded p-1 text-slate-400 hover:text-slate-700"
        >
          <X className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}

export function Select({
  value,
  onChange,
  options,
  label,
  className,
}: {
  value: string;
  onChange: (v: string) => void;
  options: { value: string; label: string }[];
  label: string;
  className?: string;
}) {
  return (
    <select
      value={value}
      onChange={(e) => onChange(e.target.value)}
      aria-label={label}
      className={cn(
        "h-10 rounded-lg border border-line bg-white px-3 text-sm text-ink shadow-sm focus:border-brand-500 focus:outline-none focus:ring-2 focus:ring-brand-100",
        className,
      )}
    >
      {options.map((o) => (
        <option key={o.value} value={o.value}>
          {o.label}
        </option>
      ))}
    </select>
  );
}

export function FilterChips<T extends string>({
  value,
  onChange,
  options,
}: {
  value: T;
  onChange: (v: T) => void;
  options: { value: T; label: string; count?: number }[];
}) {
  return (
    <div className="flex flex-wrap gap-2" role="radiogroup">
      {options.map((o) => {
        const active = o.value === value;
        return (
          <button
            key={o.value}
            type="button"
            role="radio"
            aria-checked={active}
            onClick={() => onChange(o.value)}
            className={cn(
              "inline-flex h-9 items-center gap-1.5 rounded-lg border px-3 text-sm font-medium transition-colors",
              active
                ? "border-brand-600 bg-brand-600 text-white"
                : "border-line bg-white text-slate-700 hover:border-brand-200 hover:bg-brand-50",
            )}
          >
            {o.label}
            {o.count != null && (
              <span className={cn("rounded px-1.5 text-xs", active ? "bg-white/20" : "bg-slate-100 text-slate-600")}>
                {o.count}
              </span>
            )}
          </button>
        );
      })}
    </div>
  );
}

// ── Buttons ──────────────────────────────────────────────────────────────────

type ButtonVariant = "primary" | "secondary" | "ghost" | "danger";

const buttonStyles: Record<ButtonVariant, string> = {
  primary: "bg-brand-600 text-white hover:bg-brand-700 border-brand-600",
  secondary: "bg-white text-slate-700 hover:bg-slate-50 border-line",
  ghost: "bg-transparent text-brand-700 hover:bg-brand-50 border-transparent",
  danger: "bg-white text-rose-700 hover:bg-rose-50 border-rose-200",
};

const buttonBase =
  "inline-flex h-10 items-center justify-center gap-2 rounded-lg border px-4 text-sm font-semibold shadow-sm transition-colors disabled:cursor-not-allowed disabled:opacity-60";

/** A link that looks like a button (for navigation actions). */
export function LinkButton({
  href,
  variant = "secondary",
  icon: Icon,
  className,
  children,
}: {
  href: string;
  variant?: ButtonVariant;
  icon?: React.ElementType;
  className?: string;
  children: React.ReactNode;
}) {
  return (
    <Link href={href} className={cn(buttonBase, buttonStyles[variant], className)}>
      {Icon && <Icon className="h-4 w-4" aria-hidden />}
      {children}
    </Link>
  );
}

export function Button({
  variant = "secondary",
  icon: Icon,
  loading,
  className,
  children,
  ...props
}: React.ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: ButtonVariant;
  icon?: React.ElementType;
  loading?: boolean;
}) {
  return (
    <button
      type="button"
      {...props}
      disabled={props.disabled || loading}
      className={cn(buttonBase, buttonStyles[variant], className)}
    >
      {loading ? <Loader2 className="h-4 w-4 animate-spin" aria-hidden /> : Icon ? <Icon className="h-4 w-4" aria-hidden /> : null}
      {children}
    </button>
  );
}

export function RefreshButton({ onClick, loading }: { onClick: () => void; loading?: boolean }) {
  return (
    <Button onClick={onClick} disabled={loading} icon={RefreshCw} className={cn(loading && "[&_svg]:animate-spin")}>
      Refresh
    </Button>
  );
}

// ── Feedback ─────────────────────────────────────────────────────────────────

export function ErrorNotice({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <div role="alert" className="flex flex-wrap items-center gap-3 rounded-xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-900">
      <AlertTriangle className="h-5 w-5 shrink-0 text-rose-700" aria-hidden />
      <p className="flex-1">{message}</p>
      {onRetry && (
        <Button onClick={onRetry} icon={RefreshCw}>
          Try again
        </Button>
      )}
    </div>
  );
}

export function Notice({
  tone = "brand",
  icon: Icon = AlertTriangle,
  children,
}: {
  tone?: "brand" | "monitor" | "refer" | "pass";
  icon?: React.ElementType;
  children: React.ReactNode;
}) {
  const styles = {
    brand: "border-brand-200 bg-brand-50 text-brand-800",
    monitor: "border-amber-200 bg-amber-50 text-amber-900",
    refer: "border-rose-200 bg-rose-50 text-rose-900",
    pass: "border-emerald-200 bg-emerald-50 text-emerald-900",
  }[tone];
  return (
    <div className={cn("flex items-start gap-3 rounded-xl border p-4 text-sm", styles)}>
      <Icon className="mt-0.5 h-5 w-5 shrink-0" aria-hidden />
      <div className="flex-1">{children}</div>
    </div>
  );
}

export function EmptyState({ icon: Icon, title, message }: { icon: React.ElementType; title: string; message?: string }) {
  return (
    <div className="flex flex-col items-center justify-center px-6 py-14 text-center">
      <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-full bg-brand-50 text-brand-700">
        <Icon className="h-6 w-6" aria-hidden />
      </div>
      <p className="font-semibold text-ink">{title}</p>
      {message && <p className="mt-1 max-w-md text-sm text-slate-500">{message}</p>}
    </div>
  );
}

/** Loading placeholder rows. They are table rows (<tr>), so always put them
 *  inside a <Table>, never straight into a <div> or <Card>. */
export function SkeletonRows({ rows = 6, cols = 5 }: { rows?: number; cols?: number }) {
  return (
    <>
      {Array.from({ length: rows }).map((_, i) => (
        <tr key={i} className="border-b border-line">
          {Array.from({ length: cols }).map((__, j) => (
            <td key={j} className="px-4 py-3.5">
              <div className="h-4 animate-pulse rounded bg-slate-100" style={{ width: `${55 + ((i * 7 + j * 13) % 40)}%` }} />
            </td>
          ))}
        </tr>
      ))}
    </>
  );
}

// ── Tables ───────────────────────────────────────────────────────────────────

export function Table({ head, children }: { head: React.ReactNode[]; children: React.ReactNode }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-left text-sm">
        <thead>
          <tr className="border-b border-line bg-slate-50">
            {head.map((h, i) => (
              <th key={i} scope="col" className="whitespace-nowrap px-4 py-3 text-xs font-semibold uppercase tracking-wide text-slate-600">
                {h}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>{children}</tbody>
      </table>
    </div>
  );
}

export function Pagination({
  page,
  pageSize,
  total,
  onPage,
}: {
  page: number;
  pageSize: number;
  total: number;
  onPage: (p: number) => void;
}) {
  const pages = Math.max(1, Math.ceil(total / pageSize));
  if (total <= pageSize) return null;
  const from = page * pageSize + 1;
  const to = Math.min(total, (page + 1) * pageSize);
  return (
    <div className="flex items-center justify-between gap-3 border-t border-line px-4 py-3 text-sm text-slate-600">
      <span>
        Showing {from}–{to} of {total}
      </span>
      <div className="flex items-center gap-2">
        <Button onClick={() => onPage(page - 1)} disabled={page === 0} icon={ChevronLeft} aria-label="Previous page">
          Previous
        </Button>
        <span className="hidden sm:inline">
          Page {page + 1} of {pages}
        </span>
        <Button onClick={() => onPage(page + 1)} disabled={page >= pages - 1} aria-label="Next page">
          Next <ChevronRight className="h-4 w-4" aria-hidden />
        </Button>
      </div>
    </div>
  );
}

// ── Dialog ───────────────────────────────────────────────────────────────────

export function Modal({
  title,
  onClose,
  children,
  footer,
  wide,
}: {
  title: string;
  onClose: () => void;
  children: React.ReactNode;
  footer?: React.ReactNode;
  wide?: boolean;
}) {
  const titleId = useId();
  const panel = useRef<HTMLDivElement>(null);
  const closeRef = useRef(onClose);

  useEffect(() => {
    closeRef.current = onClose;
  });

  // Runs once per opening: Escape closes, the page behind does not scroll,
  // and focus moves into the dialog (and stays there while it re-renders).
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && closeRef.current();
    window.addEventListener("keydown", onKey);
    const previous = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    panel.current?.focus();
    return () => {
      window.removeEventListener("keydown", onKey);
      document.body.style.overflow = previous;
    };
  }, []);

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-slate-900/50 p-0 sm:items-center sm:p-4" onClick={onClose}>
      <div
        ref={panel}
        role="dialog"
        aria-modal="true"
        aria-labelledby={titleId}
        tabIndex={-1}
        onClick={(e) => e.stopPropagation()}
        className={cn(
          "flex max-h-[92vh] w-full flex-col rounded-t-2xl bg-white shadow-xl outline-none sm:rounded-2xl",
          wide ? "sm:max-w-4xl" : "sm:max-w-lg",
        )}
      >
        <div className="flex items-center justify-between border-b border-line px-5 py-4">
          <h2 id={titleId} className="text-lg font-semibold text-ink">
            {title}
          </h2>
          <button type="button" onClick={onClose} aria-label="Close" className="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100">
            <X className="h-5 w-5" />
          </button>
        </div>
        <div className="flex-1 overflow-y-auto px-5 py-4">{children}</div>
        {footer && <div className="flex flex-wrap justify-end gap-2 border-t border-line px-5 py-3">{footer}</div>}
      </div>
    </div>
  );
}

export function Field({ label, children, hint }: { label: string; children: React.ReactNode; hint?: string }) {
  return (
    <label className="block space-y-1.5">
      <span className="text-sm font-medium text-slate-700">{label}</span>
      {children}
      {hint && <span className="block text-xs text-slate-500">{hint}</span>}
    </label>
  );
}

export const inputClass =
  "h-10 w-full rounded-lg border border-line bg-white px-3 text-sm text-ink placeholder-slate-400 shadow-sm focus:border-brand-500 focus:outline-none focus:ring-2 focus:ring-brand-100";

/** Label / value pair for record summaries. */
export function InfoItem({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <dt className="text-xs font-medium uppercase tracking-wide text-slate-500">{label}</dt>
      <dd className="mt-0.5 text-sm font-medium text-ink">{children ?? "—"}</dd>
    </div>
  );
}
