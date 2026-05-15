import { useEffect, useState } from "react";
import { getNotes, addNote, deleteNote } from "../api/notes";

export default function Notes() {
  const [notes, setNotes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showForm, setShowForm] = useState(false);

  const [form, setForm] = useState({
    subject_name: "",
    doctor_name: "",
    price: "",
  });

  const loadNotes = () => {
    setLoading(true);
    getNotes()
      .then((res) => setNotes(res.data))
      .finally(() => setLoading(false));
  };

  useEffect(() => {
    loadNotes();
  }, []);

  const submit = async () => {
    await addNote(form);
    setForm({ subject_name: "", doctor_name: "", price: "" });
    setShowForm(false);
    loadNotes();
  };

  const remove = async (id) => {
    if (!window.confirm("Are you sure you want to delete this note?")) return;
    await deleteNote(id);
    loadNotes();
  };

  if (loading) {
    return <div className="loading-card">Loading notes...</div>;
  }

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Notes Control</h1>
          <p className="page-subtitle">Manage all study notes and pricing details.</p>
        </div>

        <button onClick={() => setShowForm(!showForm)} className="btn-primary">
          {showForm ? "Close Form" : "+ Add New Note"}
        </button>
      </section>

      {showForm && (
        <section className="surface p-5 md:p-6">
          <div className="grid gap-3 md:grid-cols-3">
            <input
              placeholder="Subject name"
              className="input-modern"
              value={form.subject_name}
              onChange={(e) => setForm({ ...form, subject_name: e.target.value })}
            />
            <input
              placeholder="Doctor name"
              className="input-modern"
              value={form.doctor_name}
              onChange={(e) => setForm({ ...form, doctor_name: e.target.value })}
            />
            <input
              placeholder="Price"
              type="number"
              className="input-modern"
              value={form.price}
              onChange={(e) => setForm({ ...form, price: e.target.value })}
            />
          </div>

          <div className="mt-4 flex flex-wrap gap-2">
            <button onClick={submit} className="btn-primary">
              Save Note
            </button>
            <button onClick={() => setShowForm(false)} className="btn-secondary">
              Cancel
            </button>
          </div>
        </section>
      )}

      <div className="table-shell">
        <table className="table-modern">
          <thead>
            <tr>
              <th>Subject</th>
              <th>Doctor</th>
              <th>Price</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>

          <tbody>
            {notes.map((n) => (
              <tr key={n.id}>
                <td className="font-semibold text-slate-800">{n.subject_name}</td>
                <td>{n.doctor_name}</td>
                <td>{n.price}</td>
                <td>
                  <span className="badge">{String(n.status)}</span>
                </td>
                <td>
                  <button onClick={() => remove(n.id)} className="btn-danger">
                    Delete
                  </button>
                </td>
              </tr>
            ))}

            {notes.length === 0 && (
              <tr>
                <td colSpan="5" className="px-4 py-8 text-center text-slate-500">
                  No notes found
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
