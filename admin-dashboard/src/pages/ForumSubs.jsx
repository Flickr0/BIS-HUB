import { useEffect, useState } from "react";
import { getForumSubs, addForumSub, deleteForumSub } from "../api/forumSubs";

export default function ForumSubs() {
  const [subs, setSubs] = useState([]);
  const [loading, setLoading] = useState(true);
  const [name, setName] = useState("");
  const [error, setError] = useState("");

  const loadSubs = async () => {
    setLoading(true);
    try {
      const res = await getForumSubs();
      setSubs(res.data || []);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadSubs();
  }, []);

  const submit = async () => {
    if (!name.trim()) return;

    try {
      await addForumSub(name.trim());
      setName("");
      loadSubs();
    } catch (e) {
      setError("This forum subject already exists.");
      setTimeout(() => setError(""), 3000);
    }
  };

  const remove = async (id) => {
    const ok = window.confirm(
      "Are you sure you want to delete this forum subject? All related posts will be removed."
    );
    if (!ok) return;

    try {
      await deleteForumSub(id);
      loadSubs();
    } catch (e) {
      alert("Failed to delete subject");
    }
  };

  if (loading) {
    return <div className="loading-card">Loading forum subjects...</div>;
  }

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Forum Subjects</h1>
          <p className="page-subtitle">Manage categories used in the forum section.</p>
        </div>
        <span className="badge">{subs.length} categories</span>
      </section>

      <section className="surface max-w-2xl p-5">
        <div className="flex flex-col gap-3 sm:flex-row">
          <input
            className="input-modern"
            placeholder="Forum subject name"
            value={name}
            onChange={(e) => setName(e.target.value)}
          />

          <button onClick={submit} className="btn-primary whitespace-nowrap">
            Add Subject
          </button>
        </div>

        {error && <p className="mt-3 text-sm font-semibold text-red-600">{error}</p>}
      </section>

      <div className="table-shell max-w-2xl">
        <table className="table-modern">
          <thead>
            <tr>
              <th>ID</th>
              <th>Subject</th>
              <th>Action</th>
            </tr>
          </thead>
          <tbody>
            {subs.map((s) => (
              <tr key={s.id}>
                <td>{s.id}</td>
                <td className="font-semibold text-slate-800">{s.subject_name}</td>
                <td>
                  <button onClick={() => remove(s.id)} className="btn-danger">
                    Delete
                  </button>
                </td>
              </tr>
            ))}

            {subs.length === 0 && (
              <tr>
                <td colSpan="3" className="px-4 py-8 text-center text-slate-500">
                  No forum subjects yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
