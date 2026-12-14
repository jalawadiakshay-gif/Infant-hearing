import Sidebar from "@/components/sidebar";
import { RoleGate } from "@/components/role-gate";

export default function DashboardLayout({ children }: { children: React.ReactNode }) {
  return (
    <div className="min-h-screen bg-canvas">
      <Sidebar />
      <main className="lg:pl-64">
        <div className="mx-auto w-full max-w-7xl px-4 py-6 sm:px-6 lg:px-8">
          <RoleGate>{children}</RoleGate>
        </div>
      </main>
    </div>
  );
}
