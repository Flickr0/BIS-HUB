import { useEffect, useState } from "react";
import {
  sendNotification,
  getNotifications,
  deleteNotification,
  sendPopupMessage,
  getPopupMessages,
} from "../api/notifications";
import { getUsers } from "../api/users";

const apiErrorMessage = (error, fallback) => {
  const detail = error?.response?.data?.detail;
  if (typeof detail === "string") return detail;
  if (Array.isArray(detail)) {
    return detail
      .map((item) => {
        if (typeof item === "string") return item;
        const path = Array.isArray(item?.loc) ? item.loc.join(".") : "";
        return [path, item?.msg].filter(Boolean).join(": ");
      })
      .filter(Boolean)
      .join("\n") || fallback;
  }
  if (detail && typeof detail === "object") {
    return detail.msg || JSON.stringify(detail);
  }
  return fallback;
};

export default function Notifications() {
  const [form, setForm] = useState({
    user_id: "",
    title: "",
    message: "",
  });

  const [loading, setLoading] = useState(false);
  const [popupLoading, setPopupLoading] = useState(false);
  const [success, setSuccess] = useState("");
  const [popupSuccess, setPopupSuccess] = useState("");
  const [items, setItems] = useState([]);
  const [popupItems, setPopupItems] = useState([]);
  const [users, setUsers] = useState([]);
  const [popupForm, setPopupForm] = useState({
    user_id: "",
    message: "",
    expires_at: "",
    link_url: "",
    link_label: "",
  });

  const loadNotifications = async () => {
    try {
      const res = await getNotifications();
      setItems(res.data || []);
    } catch (e) {
      console.error(e);
    }
  };

  const loadPopupMessages = async () => {
    try {
      const res = await getPopupMessages();
      setPopupItems(res.data || []);
    } catch (e) {
      console.error(e);
    }
  };

  useEffect(() => {
    loadNotifications();
    loadPopupMessages();
    getUsers()
      .then((res) => {
        const payload = res.data;
        setUsers(Array.isArray(payload) ? payload : payload?.items || []);
      })
      .catch((e) => console.error(e));
  }, []);

  const submit = async () => {
    if (!form.user_id || !form.title.trim() || !form.message.trim()) {
      alert("Please complete all fields");
      return;
    }

    setLoading(true);
    setSuccess("");

    try {
      await sendNotification({
        user_id: Number(form.user_id),
        title: form.title.trim(),
        message: form.message.trim(),
      });

      setSuccess("Notification sent successfully.");

      setForm({
        user_id: "",
        title: "",
        message: "",
      });

      loadNotifications();
    } catch (e) {
      console.error(e);
      alert("Failed to send notification");
    } finally {
      setLoading(false);
    }
  };

  const submitPopup = async () => {
    if (!popupForm.user_id || !popupForm.message.trim()) {
      alert("Please complete popup target and message");
      return;
    }

    setPopupLoading(true);
    setPopupSuccess("");

    try {
      await sendPopupMessage({
        user_id: Number(popupForm.user_id),
        message: popupForm.message.trim(),
        expires_at: popupForm.expires_at
          ? new Date(popupForm.expires_at).toISOString()
          : null,
        link_url: popupForm.link_url.trim() || null,
        link_label: popupForm.link_label.trim() || null,
      });

      setPopupSuccess("Popup message sent successfully.");
      setPopupForm({
        user_id: "",
        message: "",
        expires_at: "",
        link_url: "",
        link_label: "",
      });
      loadPopupMessages();
    } catch (e) {
      console.error(e);
      alert(apiErrorMessage(e, "Failed to send popup message"));
    } finally {
      setPopupLoading(false);
    }
  };

  const remove = async (id) => {
    if (!window.confirm("Delete this notification?")) return;
    await deleteNotification(id);
    loadNotifications();
  };

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Notifications</h1>
          <p className="page-subtitle">Send direct notifications and manage sent records.</p>
        </div>
      </section>

      <section className="grid gap-5 xl:grid-cols-[1fr,1fr]">
        <div className="surface p-5 space-y-4">
          <div>
            <h2 className="text-lg font-bold text-slate-900">Send Popup Message</h2>
            <p className="mt-1 text-sm text-slate-500">
              In-app modal alert. Separate from normal notifications.
            </p>
          </div>

          <select
            className="input-modern"
            value={popupForm.user_id}
            onChange={(e) => setPopupForm({ ...popupForm, user_id: e.target.value })}
          >
            <option value="">Select target user</option>
            {users.map((u) => (
              <option key={u.id} value={u.id}>
                #{u.id} - {u.name || "Unnamed"} ({u.university_id})
              </option>
            ))}
          </select>

          <input
            className="input-modern"
            inputMode="numeric"
            placeholder="Or enter user ID manually"
            value={popupForm.user_id}
            onChange={(e) => setPopupForm({ ...popupForm, user_id: e.target.value })}
          />

          <textarea
            className="textarea-modern min-h-32"
            placeholder="Popup message content"
            value={popupForm.message}
            onChange={(e) => setPopupForm({ ...popupForm, message: e.target.value })}
          />

          <input
            className="input-modern"
            type="datetime-local"
            value={popupForm.expires_at}
            onChange={(e) => setPopupForm({ ...popupForm, expires_at: e.target.value })}
          />

          <input
            className="input-modern"
            placeholder="Optional link word, e.g. Open file"
            value={popupForm.link_label}
            onChange={(e) => setPopupForm({ ...popupForm, link_label: e.target.value })}
          />

          <input
            className="input-modern"
            placeholder="Optional link URL, https://..."
            value={popupForm.link_url}
            onChange={(e) => setPopupForm({ ...popupForm, link_url: e.target.value })}
          />

          <button onClick={submitPopup} disabled={popupLoading} className="btn-primary">
            {popupLoading ? "Sending..." : "Send Popup Message"}
          </button>

          {popupSuccess && <div className="text-sm font-semibold text-teal-700">{popupSuccess}</div>}
        </div>

        <div className="surface p-5">
          <div className="mb-3 flex items-center justify-between">
            <h2 className="text-lg font-bold text-slate-900">Popup Messages</h2>
            <span className="badge">{popupItems.length} items</span>
          </div>

          <div className="space-y-3">
            {popupItems.map((n) => (
              <div key={n.id} className="rounded-xl border border-slate-200 bg-slate-50 p-3">
                <div className="font-semibold text-slate-800">{n.message}</div>
                <div className="mt-2 text-xs font-semibold text-slate-500">
                  Target: #{n.user_id}
                  {n.user?.name ? ` - ${n.user.name}` : ""}
                  {` · ${n.status || (n.is_read ? "read" : "unread")}`}
                  {n.expires_at ? ` · expires ${new Date(n.expires_at).toLocaleString()}` : ""}
                  {n.link_label ? ` · link: ${n.link_label}` : ""}
                </div>
              </div>
            ))}

            {popupItems.length === 0 && (
              <div className="rounded-xl border border-dashed border-slate-200 p-6 text-center text-sm text-slate-500">
                No popup messages found.
              </div>
            )}
          </div>
        </div>
      </section>

      <section className="mt-5 grid gap-5 xl:grid-cols-[1fr,1fr]">
        <div className="surface p-5 space-y-4">
          <h2 className="text-lg font-bold text-slate-900">Send Notification</h2>

          <select
            className="input-modern"
            value={form.user_id}
            onChange={(e) => setForm({ ...form, user_id: e.target.value })}
          >
            <option value="">Select target user</option>
            {users.map((u) => (
              <option key={u.id} value={u.id}>
                #{u.id} - {u.name || "Unnamed"} ({u.university_id})
              </option>
            ))}
          </select>

          <input
            className="input-modern"
            inputMode="numeric"
            placeholder="Or enter user ID manually"
            value={form.user_id}
            onChange={(e) => setForm({ ...form, user_id: e.target.value })}
          />

          <input
            className="input-modern"
            placeholder="Notification title"
            value={form.title}
            onChange={(e) => setForm({ ...form, title: e.target.value })}
          />

          <textarea
            className="textarea-modern min-h-32"
            placeholder="Notification body"
            value={form.message}
            onChange={(e) => setForm({ ...form, message: e.target.value })}
          />

          <button onClick={submit} disabled={loading} className="btn-primary">
            {loading ? "Sending..." : "Send"}
          </button>

          {success && <div className="text-sm font-semibold text-teal-700">{success}</div>}
        </div>

        <div className="surface p-5">
          <div className="mb-3 flex items-center justify-between">
            <h2 className="text-lg font-bold text-slate-900">Sent Notifications</h2>
            <span className="badge">{items.length} items</span>
          </div>

          <div className="space-y-3">
            {items.map((n) => (
              <div key={n.id} className="rounded-xl border border-slate-200 bg-slate-50 p-3">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="font-semibold text-slate-800">{n.title}</div>
                    <div className="mt-1 text-sm text-slate-600">{n.message}</div>
                    <div className="mt-2 text-xs font-semibold text-slate-500">
                      Target: #{n.user_id}
                      {n.user?.name ? ` - ${n.user.name}` : ""}
                      {n.is_read ? " · read" : " · unread"}
                    </div>
                  </div>

                  <button
                    onClick={() => remove(n.id)}
                    className="text-xs font-semibold text-red-600"
                  >
                    Delete
                  </button>
                </div>
              </div>
            ))}

            {items.length === 0 && (
              <div className="rounded-xl border border-dashed border-slate-200 p-6 text-center text-sm text-slate-500">
                No notifications found.
              </div>
            )}
          </div>
        </div>
      </section>
    </div>
  );
}
