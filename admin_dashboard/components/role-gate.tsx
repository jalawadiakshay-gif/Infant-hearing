"use client";

import { usePathname } from "next/navigation";
import { Eye, Lock } from "lucide-react";
import { useAuth } from "@/components/auth-provider";
import { EmptyState } from "@/components/ui";
import { isAdminOnlyPath } from "@/lib/staff";

/**
 * Read-only viewers (doctors, district officials): a line saying what they
 * see, and the administrators' pages replaced by a short explanation instead
 * of errors. The API routes refuse them anyway.
 */
export function RoleGate({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const { role, district } = useAuth();
  if (role !== "viewer") return <>{children}</>;
  return (
    <>
      <p className="no-print mb-4 flex items-center gap-2 text-xs font-medium text-slate-500">
        <Eye className="h-4 w-4" aria-hidden />
        Read-only access{district ? ` · ${district} district only` : " · all districts"}
      </p>
      {isAdminOnlyPath(pathname) ? (
        <div className="rounded-xl border border-line bg-white">
          <EmptyState
            icon={Lock}
            title="For programme administrators"
            message="Your account can open babies' records, reports and figures, but this page is only for administrators."
          />
        </div>
      ) : (
        children
      )}
    </>
  );
}
