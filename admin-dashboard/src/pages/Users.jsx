import { useEffect, useMemo, useState } from "react";
import { getStoredUser } from "../api/auth";
import { getUsers, makeAdmin, removeAdmin } from "../api/users";

export default function Users() {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);

  const viewer = useMemo(() => getStoredUser(), []);
  const canManageAdmins = viewer?.is_owner === true;

  useEffect(() => {
    getUsers()
      .then((res) => setUsers(res.data))
      .finally(() => setLoading(false));
  }, []);

  const promote = async (id) => {
    if (!canManageAdmins) return;
    await makeAdmin(id);
    setUsers((prev) =>
      prev.map((u) => (u.id === id ? { ...u, is_admin: true } : u)),
    );
  };

  const demote = async (id) => {
    if (!canManageAdmins) return;
    const ok = window.confirm("Are you sure you want to remove admin role?");
    if (!ok) return;

    try {
      await removeAdmin(id);
      setUsers((prev) =>
        prev.map((u) => (u.id === id ? { ...u, is_admin: false } : u)),
      );
    } catch (e) {
      console.error(e);
      const status = e?.response?.status;
      if (status === 404 || status === 405) {
        alert("Remove-admin endpoint is not available on server yet.");
        return;
      }
      if (status === 403) {
        alert("Only owner can change admin roles.");
        return;
      }
      alert("Failed to remove admin role.");
    }
  };

  if (loading) {
    return <div className="loading-card">Loading users...</div>;
  }

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Users</h1>
          <p className="page-subtitle">
            Review platform members and grant administrator permissions.
          </p>
        </div>
        <span className="badge">{users.length} total users</span>
      </section>

      {!canManageAdmins && (
        <div className="mb-4 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-800">
          Admin roles can be changed by the app owner only.
        </div>
      )}

      <div className="table-shell">
        <table className="table-modern">
          <thead>
            <tr>
              <th>ID</th>
              <th>University ID</th>
              <th>Name</th>
              <th>College</th>
              <th>Year</th>
              <th>Group</th>
              <th>Role</th>
              <th>Action</th>
            </tr>
          </thead>

          <tbody>
            {users.map((u) => (
              <tr key={u.id}>
                <td>{u.id}</td>
                <td>{u.university_id}</td>
                <td className="font-semibold text-slate-800">{u.name}</td>
                <td>{u.college || "-"}</td>
                <td>{u.study_year || 1}</td>
                <td>{u.study_group || "A"}</td>
                <td>
                  {u.is_owner ? (
                    <span className="badge border-amber-300 bg-amber-100 text-amber-800">
                      Owner
                    </span>
                  ) : u.is_admin ? (
                    <span className="badge border-teal-200 bg-teal-50 text-teal-700">
                      Admin
                    </span>
                  ) : (
                    <span className="badge">User</span>
                  )}
                </td>
                <td>
                  {u.is_owner ? (
                    <span className="text-xs text-slate-500">Owner</span>
                  ) : !canManageAdmins ? (
                    <span className="text-xs text-slate-500">Owner only</span>
                  ) : !u.is_admin ? (
                    <button
                      onClick={() => promote(u.id)}
                      className="btn-primary px-3 py-2"
                    >
                      Make Admin
                    </button>
                  ) : (
                    <button
                      onClick={() => demote(u.id)}
                      className="btn-secondary border-red-200 text-red-700 hover:bg-red-50"
                    >
                      Remove Admin
                    </button>
                  )}
                </td>
              </tr>
            ))}

            {users.length === 0 && (
              <tr>
                <td colSpan="8" className="px-4 py-8 text-center text-slate-500">
                  No users found
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
