const toneMap = {
  teal: "from-teal-500/20 to-teal-100/50 text-teal-900",
  sky: "from-sky-500/20 to-sky-100/50 text-sky-900",
  amber: "from-amber-500/20 to-amber-100/50 text-amber-900",
  rose: "from-rose-500/20 to-rose-100/50 text-rose-900",
};

export default function StatCard({ title, value, tone = "teal" }) {
  return (
    <div className="surface overflow-hidden p-5 transition duration-300 hover:-translate-y-1 hover:shadow-[0_24px_40px_-28px_rgba(14,116,144,0.6)]">
      <div
        className={`mb-4 inline-flex rounded-xl bg-gradient-to-br px-3 py-2 text-xs font-bold uppercase tracking-[0.18em] ${
          toneMap[tone] || toneMap.teal
        }`}
      >
        {title}
      </div>
      <p className="text-4xl font-extrabold text-slate-900">{value}</p>
      <p className="mt-1 text-xs text-slate-500">Live dashboard metric</p>
    </div>
  );
}
