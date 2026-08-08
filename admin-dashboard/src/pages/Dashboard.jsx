import { useEffect, useState } from "react";
import StatCard from "../components/StatCard";
import {
  getDashboardStats,
  getDashboardAnalytics,
} from "../api/dashboard";

const ACTION_LABELS = {
  study_view: "Study Materials",
  forum_view: "Forum",
  notes_view: "Notes",
  login: "Login",
};

const ACTION_COLORS = {
  study_view: "#2F6BFF",
  forum_view: "#E84393",
  notes_view: "#00B894",
  login: "#F97316",
};

const YEAR_COLORS = {
  1: "#2F6BFF",
  2: "#00B894",
  3: "#F97316",
  4: "#E84393",
};

const GROUP_COLORS = {
  A: "#7C3AED",
  B: "#E84393",
  C: "#0EA5E9",
  D: "#F59E0B",
};

function SectionTitle({ children }) {
  return (
    <p className="mb-3 inline-flex rounded-full bg-teal-50 px-3 py-1 text-xs font-bold uppercase tracking-[0.22em] text-teal-700">
      {children}
    </p>
  );
}

function MetricChip({ label, value, unit, color }) {
  return (
    <div className="flex flex-col items-center rounded-xl px-2 py-3" style={{ backgroundColor: `${color}1f` }}>
      <p className="text-2xl font-extrabold text-slate-900">{value}</p>
      <p className="text-xs font-bold" style={{ color }}>{label}</p>
      <p className="text-[10px] text-slate-500">{unit}</p>
    </div>
  );
}

function BarRow({ label, value, suffix, pct, color }) {
  return (
    <div className="mb-3">
      <div className="flex items-center justify-between text-sm">
        <span className="font-semibold text-slate-700">{label}</span>
        <span className="font-bold text-slate-900">{value} <span className="text-xs font-medium text-slate-500">{suffix}</span></span>
      </div>
      <div className="mt-1.5 h-2 w-full overflow-hidden rounded" style={{ backgroundColor: `${color}2b` }}>
        <div className="h-full rounded" style={{ width: `${Math.max(pct * 100, 2)}%`, backgroundColor: color }} />
      </div>
    </div>
  );
}

function DistributionChart({ title, data, colorFor }) {
  const entries = Object.entries(data || {});
  const total = entries.reduce((sum, [, v]) => sum + (Number(v) || 0), 0);
  if (!total) return null;

  return (
    <div className="surface overflow-hidden p-6">
      <p className="mb-4 text-sm font-bold text-slate-800">{title}</p>
      {entries.map(([key, val]) => {
        const color = colorFor(key);
        return (
          <BarRow
            key={key}
            label={key}
            value={val}
            suffix="students"
            pct={Number(val) / total}
            color={color}
          />
        );
      })}
    </div>
  );
}

function EmptyState({ message }) {
  return (
    <div className="w-full rounded-xl bg-slate-100/70 p-4 text-center text-xs text-slate-500">
      {message}
    </div>
  );
}

export default function Dashboard() {
  const [stats, setStats] = useState(null);
  const [analytics, setAnalytics] = useState(null);

  useEffect(() => {
    getDashboardStats().then(res => setStats(res.data));
    getDashboardAnalytics()
      .then(res => setAnalytics(res.data))
      .catch(() => setAnalytics(null));
  }, []);

  if (!stats) return <div className="loading-card">Loading dashboard...</div>;

  const a = analytics || {};
  const today = a.today || {};
  const dau = today.dau ?? today.unique_users ?? 0;
  const wau = a.wau ?? 0;
  const mau = a.mau ?? 0;
  const yau = a.yau ?? 0;
  const growth = a.growth_rate ?? 0;
  const allTime = a.all_time_sessions ?? 0;

  const daily = a.daily_last_30_days || {};
  const topDays = Object.entries(daily)
    .filter(([, v]) => Number(v) > 0)
    .sort(([, x], [, y]) => Number(y) - Number(x))
    .slice(0, 7);
  const maxDay = topDays.length ? Number(topDays[0][1]) : 0;

  const actions = Object.entries(a.action_breakdown || {});
  const maxAction = actions.length
    ? Math.max(...actions.map(([, v]) => Number(v?.count ?? v) || 0))
    : 0;

  const hasAnalyticsData = Number(dau) > 0 || Number(allTime) > 0;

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

      <section className="space-y-6">
        <div className="flex flex-col gap-1">
          <SectionTitle>Student Distribution</SectionTitle>
          <h2 className="page-title text-xl md:text-2xl">Where students are</h2>
          <p className="page-subtitle">Registered students broken down by study year and group.</p>
        </div>
        <div className="grid gap-4 lg:grid-cols-2">
          <DistributionChart title="By study year" data={stats.year_distribution} colorFor={key => YEAR_COLORS[key] || "#0EA5E9"} />
          <DistributionChart title="By group" data={stats.group_distribution} colorFor={key => GROUP_COLORS[String(key).toUpperCase()] || "#2F6BFF"} />
        </div>
      </section>

      <section className="space-y-6">
        <div className="flex flex-col gap-1">
          <SectionTitle>Usage Analytics</SectionTitle>
          <h2 className="page-title text-xl md:text-2xl">How students use the app</h2>
          <p className="page-subtitle">Activity tracked from real usage of the mobile app.</p>
        </div>

        <div className="surface overflow-hidden p-6">
          <div className="mb-5 flex items-center gap-2">
            <span className="flex h-9 w-9 items-center justify-center rounded-xl text-white" style={{ backgroundColor: "#2F6BFF" }}>👥</span>
            <div>
              <p className="text-sm font-bold text-slate-800">Active Users</p>
              <p className="text-xs text-slate-500">Unique users engaging with the app</p>
            </div>
          </div>
          {!hasAnalyticsData ? (
            <EmptyState message="Not enough data yet. Analytics will populate automatically as students use the app." />
          ) : (
            <>
              <div className="grid grid-cols-2 gap-2 md:grid-cols-4">
                <MetricChip label="Today" value={dau} unit="users" color="#0EA5E9" />
                <MetricChip label="Last 7 days" value={wau} unit="users" color="#00B894" />
                <MetricChip label="Last 30 days" value={mau} unit="users" color="#7C3AED" />
                <MetricChip label="Last year" value={yau} unit="users" color="#F97316" />
              </div>
              <div className="mt-4 flex flex-wrap items-center gap-3">
                <span
                  className={`inline-flex items-center gap-1 rounded-full px-3 py-1 text-xs font-semibold ${
                    Number(growth) >= 0
                      ? "bg-emerald-50 text-emerald-700"
                      : "bg-red-50 text-red-700"
                  }`}
                >
                  {Number(growth) >= 0 ? "▲" : "▼"} {Number(growth).toFixed(1)}% vs last month
                </span>
                <span className="text-xs text-slate-500">All-time: {allTime} sessions</span>
              </div>
            </>
          )}
        </div>

        <div className="grid gap-4 lg:grid-cols-2">
          <div className="surface overflow-hidden p-6">
            <p className="mb-4 text-sm font-bold text-slate-800">Most Visited Sections</p>
            {actions.length === 0 ? (
              <EmptyState message="No visits recorded yet." />
            ) : (
              actions.map(([key, val]) => {
                const count = Number(val?.count ?? val) || 0;
                const unique = Number(val?.unique_users ?? 0) || 0;
                const color = ACTION_COLORS[key] || "#0EA5E9";
                return (
                  <div key={key} className="mb-3">
                    <div className="flex items-center justify-between text-sm">
                      <span className="flex items-center gap-2 font-semibold text-slate-700">
                        <span className="h-2 w-2 rounded-full" style={{ backgroundColor: color }} />
                        {ACTION_LABELS[key] || key}
                      </span>
                      <span className="font-bold text-slate-900">
                        {count} <span className="text-xs font-medium text-slate-500">visits</span>
                        <span className="ml-2 text-xs font-medium text-slate-400">({unique} students)</span>
                      </span>
                    </div>
                    <div className="mt-1.5 h-2 w-full overflow-hidden rounded" style={{ backgroundColor: `${color}2b` }}>
                      <div className="h-full rounded" style={{ width: `${Math.max((count / Math.max(maxAction, 1)) * 100, 2)}%`, backgroundColor: color }} />
                    </div>
                  </div>
                );
              })
            )}
          </div>

          <div className="surface overflow-hidden p-6">
            <p className="mb-4 text-sm font-bold text-slate-800">Busiest Days (last 30 days)</p>
            {topDays.length === 0 ? (
              <EmptyState message="No activity in the last 30 days." />
            ) : (
              topDays.map(([date, count]) => {
                const parts = date.split("-");
                const label = parts.length === 3 ? `${parts[1]}/${parts[2]}` : date;
                return (
                  <BarRow
                    key={date}
                    label={label}
                    value={count}
                    suffix="visits"
                    pct={Number(count) / Math.max(maxDay, 1)}
                    color="#F97316"
                  />
                );
              })
            )}
          </div>
        </div>

        <div className="grid gap-4 lg:grid-cols-2">
          <DistributionChart title="Active users by year (last 30 days)" data={a.year_distribution} colorFor={key => YEAR_COLORS[key] || "#0EA5E9"} />
          <DistributionChart title="Active users by group (last 30 days)" data={a.group_distribution} colorFor={key => GROUP_COLORS[String(key).toUpperCase()] || "#2F6BFF"} />
        </div>
      </section>
    </div>
  );
}
