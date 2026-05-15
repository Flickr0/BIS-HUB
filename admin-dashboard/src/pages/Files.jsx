import { useEffect, useState } from "react";
import { getAllSubjects, getFiles, addFile, deleteFile } from "../api/study";

export default function Files() {
  const [subjects, setSubjects] = useState([]);
  const [subjectId, setSubjectId] = useState("");
  const [files, setFiles] = useState([]);

  const [fileName, setFileName] = useState("");
  const [fileUrl, setFileUrl] = useState("");

  useEffect(() => {
    getAllSubjects().then((all) => {
      setSubjects(all || []);
    });
  }, []);

  useEffect(() => {
    if (!subjectId) return;
    getFiles(subjectId).then((res) => {
      setFiles(res.data || []);
    });
  }, [subjectId]);

  const submit = async () => {
    if (!subjectId || !fileName || !fileUrl) return;

    await addFile({
      subject_id: Number(subjectId),
      title: fileName,
      drive_url: fileUrl,
    });

    setFileName("");
    setFileUrl("");

    const res = await getFiles(subjectId);
    setFiles(res.data || []);
  };

  const remove = async (id) => {
    if (!window.confirm("Are you sure you want to delete this file?")) return;
    await deleteFile(id);
    setFiles((prev) => prev.filter((f) => f.id !== id));
  };

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Files</h1>
          <p className="page-subtitle">Upload and manage subject resources links.</p>
        </div>
      </section>

      <section className="surface p-5 space-y-4">
        <div className="max-w-md">
          <label className="mb-2 block text-sm font-semibold text-slate-700">Subject</label>
          <select
            value={subjectId}
            onChange={(e) => setSubjectId(e.target.value)}
            className="select-modern"
          >
            <option value="">Select subject</option>
            {subjects.map((s) => (
              <option key={s.id} value={s.id}>
                {s.name} (Y{s.year} - T{s.term})
              </option>
            ))}
          </select>
        </div>

        <div className="grid gap-3 md:grid-cols-[1fr,1fr,auto]">
          <input
            className="input-modern"
            placeholder="File name"
            value={fileName}
            onChange={(e) => setFileName(e.target.value)}
          />

          <input
            className="input-modern"
            placeholder="File URL"
            value={fileUrl}
            onChange={(e) => setFileUrl(e.target.value)}
          />

          <button onClick={submit} className="btn-primary whitespace-nowrap">
            Add File
          </button>
        </div>
      </section>

      <div className="table-shell">
        <table className="table-modern">
          <thead>
            <tr>
              <th>ID</th>
              <th>Name</th>
              <th>Link</th>
              <th>Action</th>
            </tr>
          </thead>
          <tbody>
            {files.map((f) => (
              <tr key={f.id}>
                <td>{f.id}</td>
                <td className="font-semibold text-slate-800">{f.title}</td>
                <td>
                  <a
                    href={f.drive_url}
                    target="_blank"
                    rel="noreferrer"
                    className="font-semibold text-sky-700 underline decoration-sky-300 underline-offset-4"
                  >
                    Open file
                  </a>
                </td>
                <td>
                  <button onClick={() => remove(f.id)} className="btn-danger">
                    Delete
                  </button>
                </td>
              </tr>
            ))}

            {files.length === 0 && (
              <tr>
                <td colSpan="4" className="px-4 py-8 text-center text-slate-500">
                  No files found
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
