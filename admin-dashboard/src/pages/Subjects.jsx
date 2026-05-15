import { useEffect, useState } from "react";
import { getSubjects, addSubject, deleteSubject } from "../api/study";

export default function Subjects() {
  const [subjects, setSubjects] = useState([]);
  const [year, setYear] = useState(1);
  const [term, setTerm] = useState(1);

  const [showAdd, setShowAdd] = useState(false);
  const [newName, setNewName] = useState("");

  const loadSubjects = async () => {
    try {
      const res = await getSubjects(year, term);
      setSubjects(res.data || []);
    } catch (e) {
      console.error(e);
    }
  };

  useEffect(() => {
    loadSubjects();
  }, [year, term]);

  const submitAdd = async () => {
    if (!newName.trim()) {
      alert("Please enter subject name");
      return;
    }

    try {
      await addSubject({
        name: newName.trim(),
        year,
        term,
      });

      setNewName("");
      setShowAdd(false);
      loadSubjects();
    } catch (e) {
      console.error(e);
      alert("Failed to add subject");
    }
  };

  const remove = async (id) => {
    const ok = window.confirm(
      "Are you sure you want to delete this subject? Linked files may also be removed."
    );
    if (!ok) return;

    try {
      await deleteSubject(id);
      loadSubjects();
    } catch (e) {
      console.error(e);
      alert("Failed to delete subject");
    }
  };

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Subjects</h1>
          <p className="page-subtitle">Manage curriculum subjects by year and term.</p>
        </div>

        <button onClick={() => setShowAdd(!showAdd)} className="btn-primary">
          {showAdd ? "Close Form" : "+ Add Subject"}
        </button>
      </section>

      <section className="surface p-4">
        <div className="grid gap-3 sm:grid-cols-2 lg:max-w-md">
          <select
            className="select-modern"
            value={year}
            onChange={(e) => setYear(Number(e.target.value))}
          >
            <option value={1}>Year 1</option>
            <option value={2}>Year 2</option>
            <option value={3}>Year 3</option>
            <option value={4}>Year 4</option>
          </select>

          <select
            className="select-modern"
            value={term}
            onChange={(e) => setTerm(Number(e.target.value))}
          >
            <option value={1}>Term 1</option>
            <option value={2}>Term 2</option>
          </select>
        </div>
      </section>

      {showAdd && (
        <section className="surface max-w-xl p-5">
          <input
            className="input-modern"
            placeholder="Subject name"
            value={newName}
            onChange={(e) => setNewName(e.target.value)}
          />

          <div className="mt-3">
            <button onClick={submitAdd} className="btn-primary">
              Save Subject
            </button>
          </div>
        </section>
      )}

      <div className="table-shell">
        <table className="table-modern">
          <thead>
            <tr>
              <th>ID</th>
              <th>Name</th>
              <th className="w-40">Actions</th>
            </tr>
          </thead>

          <tbody>
            {subjects.map((s) => (
              <tr key={s.id}>
                <td>{s.id}</td>
                <td className="font-semibold text-slate-800">{s.name}</td>
                <td>
                  <button onClick={() => remove(s.id)} className="btn-danger">
                    Delete
                  </button>
                </td>
              </tr>
            ))}

            {subjects.length === 0 && (
              <tr>
                <td colSpan="3" className="px-4 py-8 text-center text-slate-500">
                  No subjects available
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
