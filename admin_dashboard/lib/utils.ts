import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";
import type { Gender } from "./types";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export function formatDate(date: Date | string | null | undefined): string {
  if (!date) return "—";
  const d = typeof date === "string" ? new Date(date) : date;
  if (Number.isNaN(d.getTime())) return "—";
  return d.toLocaleDateString("en-IN", { day: "2-digit", month: "short", year: "numeric" });
}

export function formatDateTime(date: Date | string | null | undefined): string {
  if (!date) return "—";
  const d = typeof date === "string" ? new Date(date) : date;
  if (Number.isNaN(d.getTime())) return "—";
  return d.toLocaleString("en-IN", { day: "2-digit", month: "short", year: "numeric", hour: "numeric", minute: "2-digit" });
}

export function formatRelativeDate(date: Date | string | null | undefined): string {
  if (!date) return "—";
  const d = typeof date === "string" ? new Date(date) : date;
  if (Number.isNaN(d.getTime())) return "—";
  const days = Math.floor((Date.now() - d.getTime()) / (1000 * 60 * 60 * 24));
  if (days <= 0) return "Today";
  if (days === 1) return "Yesterday";
  if (days < 7) return `${days} days ago`;
  if (days < 14) return "1 week ago";
  if (days < 30) return `${Math.floor(days / 7)} weeks ago`;
  return formatDate(d);
}

/** Age as a clinician would say it: days, weeks, months or years. */
export function ageLabel(dob: string | null | undefined, at: Date = new Date()): string {
  if (!dob) return "—";
  const d = new Date(dob);
  const days = Math.floor((at.getTime() - d.getTime()) / (1000 * 60 * 60 * 24));
  if (days < 0) return "—";
  if (days < 14) return `${days} day${days === 1 ? "" : "s"}`;
  if (days < 90) return `${Math.floor(days / 7)} weeks`;
  let months = (at.getFullYear() - d.getFullYear()) * 12 + at.getMonth() - d.getMonth();
  if (at.getDate() < d.getDate()) months--;
  if (months < 24) return `${months} months`;
  return `${Math.floor(months / 12)} years`;
}

export function genderLabel(g: Gender | string | null | undefined): string {
  switch (g) {
    case "M":
      return "Male";
    case "F":
      return "Female";
    case "O":
      return "Other";
    default:
      return "—";
  }
}

export function pct(part: number, whole: number): string {
  return whole > 0 ? `${Math.round((part * 100) / whole)}%` : "—";
}

/**
 * Downloads rows as a CSV file that opens correctly in Excel:
 * UTF-8 BOM (Indian names), quotes escaped, and cells starting with
 * = + - @ prefixed with ' so they are never run as formulas.
 */
export function downloadCsv(filename: string, header: string[], rows: (string | number | null | undefined)[][]) {
  const cell = (v: string | number | null | undefined) => {
    let s = v == null ? "" : String(v);
    if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return `"${s.replace(/"/g, '""')}"`;
  };
  const csv = [header, ...rows].map((r) => r.map(cell).join(",")).join("\r\n");
  const blob = new Blob(["﻿" + csv], { type: "text/csv;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

export function todayStamp(): string {
  return new Date().toISOString().slice(0, 10);
}
