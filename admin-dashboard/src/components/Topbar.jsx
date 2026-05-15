import { useNavigate } from "react-router-dom";
import { logout } from "../api/auth";

export default function Topbar() {
  const nav = useNavigate();
  const today = new Date().toLocaleDateString("en-GB", {
    weekday: "short",
    day: "2-digit",
    month: "short",
    year: "numeric",
  });

  const handleLogout = () => {
    logout();
    nav("/login");
  };

  return (
    <div className="sticky top-0 z-10 border-b border-white/50 bg-white/70 backdrop-blur">
      <div className="mx-auto flex h-16 w-full max-w-[1400px] items-center justify-between px-4 md:px-6 lg:px-8">
        <div>
          <p className="text-[11px] font-bold uppercase tracking-[0.22em] text-slate-500">
            Admin Console
          </p>
          <h1 className="text-lg font-extrabold text-slate-900">
            Dashboard Workspace
          </h1>
        </div>

        <div className="flex items-center gap-2">
          <span className="badge">{today}</span>
          <button onClick={handleLogout} className="btn-secondary px-3 py-2">
            Logout
          </button>
        </div>
      </div>
    </div>
  );
}
