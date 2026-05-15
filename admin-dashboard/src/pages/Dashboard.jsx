import { useEffect, useState } from "react";
import StatCard from "../components/StatCard";
import { getDashboardStats } from "../api/dashboard";

export default function Dashboard() {
  const [stats, setStats] = useState(null);

  useEffect(() => {
    getDashboardStats().then(res => setStats(res.data));
  }, []);

  if (!stats) return <div className="loading-card">Loading dashboard...</div>;

  return (
    <div className="page-wrap">
      <section className="surface overflow-hidden p-6 md:p-8">
        <div className="grid gap-6 lg:grid-cols-[1.4fr,1fr] lg:items-center">
          <div>
            <p className="mb-3 inline-flex rounded-full bg-teal-50 px-3 py-1 text-xs font-bold uppercase tracking-[0.22em] text-teal-700">
              System Overview
            </p>
            <h1 className="page-title">
              Welcome back to your
              {" "}
              <span className="text-gradient">Admin Command Center</span>
            </h1>
            <p className="page-subtitle mt-3 max-w-2xl">
              Monitor platform activity and manage your core resources from one
              unified dashboard.
            </p>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-2xl border border-teal-100 bg-teal-50/70 p-4">
              <p className="text-xs font-semibold uppercase tracking-widest text-teal-700">
                Active Users
              </p>
              <p className="mt-2 text-3xl font-extrabold text-teal-900">
                {stats.users}
              </p>
            </div>
            <div className="rounded-2xl border border-sky-100 bg-sky-50/70 p-4">
              <p className="text-xs font-semibold uppercase tracking-widest text-sky-700">
                New Orders
              </p>
              <p className="mt-2 text-3xl font-extrabold text-sky-900">
                {stats.orders}
              </p>
            </div>
          </div>
        </div>
      </section>

      <section className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        <StatCard title="Users" value={stats.users} tone="teal" />
        <StatCard title="Notes" value={stats.notes} tone="sky" />
        <StatCard title="Orders" value={stats.orders} tone="amber" />
        <StatCard title="Posts" value={stats.posts} tone="rose" />
      </section>
    </div>
  );
}
