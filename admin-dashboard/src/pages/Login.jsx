import { useState } from "react";
import { useNavigate } from "react-router-dom";
import { login } from "../api/auth";

export default function Login() {
  const [university_id, setId] = useState("");
  const [password, setPassword] = useState("");
  const nav = useNavigate();

  const submit = async () => {
    try {
      const res = await login({ university_id, password });

      if (!res.user?.is_admin && !res.user?.is_owner) {
        alert("مش أدمن");
        return;
      }

      nav("/");
    } catch {
      alert("Login غلط");
    }
  };

  return (
    <div className="relative min-h-screen overflow-hidden bg-slate-950 px-4 py-10">
      <div className="absolute inset-0 bg-[radial-gradient(circle_at_top_right,_rgba(45,212,191,0.25),_transparent_36%),radial-gradient(circle_at_left,_rgba(56,189,248,0.2),_transparent_34%)]" />
      <div className="relative mx-auto grid w-full max-w-5xl overflow-hidden rounded-3xl border border-white/20 bg-white/95 shadow-2xl lg:grid-cols-[1.1fr,1fr]">
        <section className="hidden bg-slate-900 p-10 text-white lg:block">
          <p className="inline-flex rounded-full border border-white/20 px-3 py-1 text-xs font-bold uppercase tracking-[0.26em] text-teal-200">
            Admin Panel
          </p>
          <h1 className="mt-5 text-4xl font-extrabold leading-tight">
            Manage your platform with clarity and confidence.
          </h1>
          <p className="mt-4 max-w-md text-sm text-slate-300">
            Secure access for administrators only. Track users, notes, orders,
            content, and all academic workflows in one dashboard.
          </p>

          <div className="mt-8 grid gap-3 text-sm">
            <div className="rounded-xl border border-white/10 bg-white/5 p-3">
              Fast moderation tools
            </div>
            <div className="rounded-xl border border-white/10 bg-white/5 p-3">
              Centralized data view
            </div>
            <div className="rounded-xl border border-white/10 bg-white/5 p-3">
              Structured workflow control
            </div>
          </div>
        </section>

        <section className="p-6 sm:p-10">
          <p className="text-sm font-semibold uppercase tracking-[0.24em] text-teal-700">
            Sign in
          </p>
          <h2 className="mt-2 text-3xl font-extrabold text-slate-900">
            Admin Login
          </h2>
          <p className="mt-2 text-sm text-slate-500">
            Use your university ID and password to continue.
          </p>

          <div className="mt-8 space-y-4">
            <div>
              <label className="mb-2 block text-sm font-semibold text-slate-700">
                University ID
              </label>
              <input
                className="input-modern"
                placeholder="Enter your ID"
                value={university_id}
                onChange={(e) => setId(e.target.value)}
                onKeyDown={(e) => e.key === "Enter" && submit()}
              />
            </div>

            <div>
              <label className="mb-2 block text-sm font-semibold text-slate-700">
                Password
              </label>
              <input
                type="password"
                className="input-modern"
                placeholder="Enter your password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                onKeyDown={(e) => e.key === "Enter" && submit()}
              />
            </div>
          </div>

          <button onClick={submit} className="btn-primary mt-7 w-full">
            Login
          </button>
        </section>
      </div>
    </div>
  );
}

