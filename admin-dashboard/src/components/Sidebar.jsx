import { NavLink } from "react-router-dom";

const Item = ({ to, label }) => (
  <NavLink
    to={to}
    className={({ isActive }) =>
      `block rounded-xl px-3 py-2.5 text-sm font-semibold transition ${
        isActive
          ? "bg-gradient-to-r from-teal-500/25 to-sky-500/20 text-slate-50 ring-1 ring-teal-300/30"
          : "text-slate-300 hover:bg-white/10 hover:text-white"
      }`
    }
  >
    {label}
  </NavLink>
);

export default function Sidebar() {
  return (
    <aside className="border-b border-slate-700/40 bg-slate-950 px-4 py-4 text-white lg:sticky lg:top-0 lg:h-screen lg:w-72 lg:overflow-y-auto lg:border-b-0 lg:border-r lg:border-slate-700/30 lg:px-5 lg:py-6">
      <div className="mb-4 rounded-2xl border border-white/10 bg-gradient-to-br from-teal-600/25 via-sky-600/10 to-indigo-600/20 p-4">
        <p className="text-xs uppercase tracking-[0.24em] text-slate-300">
          Control Panel
        </p>
        <h2 className="mt-1 text-2xl font-extrabold">Admin</h2>
        <p className="mt-1 text-xs text-slate-300">
          Manage users, data, and workflows.
        </p>
      </div>

      <nav className="grid grid-cols-2 gap-2 md:grid-cols-4 lg:grid-cols-1">
        <Item to="/" label="Dashboard" />
        <Item to="/users" label="Users" />
        <Item to="/notes" label="Notes" />
        <Item to="/orders" label="Orders" />
        <Item to="/subjects" label="Subjects" />
        <Item to="/files" label="Files" />
        <Item to="/forum" label="Forum" />
        <Item to="/forum-subs" label="Forum Subs" />
        <Item to="/notifications" label="Notifications" />
        <Item to="/schedule" label="Schedule" />
      </nav>
    </aside>
  );
}
