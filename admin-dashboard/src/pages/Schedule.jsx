import { useEffect, useMemo, useState } from "react";
import {
  getSchedule,
  addSchedule,
  deleteSchedule,
  getScheduleGroups,
  updateScheduleGroups,
} from "../api/schedule";

const ALL_GROUPS = ["A", "B", "C", "D"];

const dayKeyFromDate = (date) => {
  const day = date.getDay();
  switch (day) {
    case 0:
      return "sun";
    case 1:
      return "mon";
    case 2:
      return "tue";
    case 3:
      return "wed";
    case 4:
      return "thu";
    case 5:
      return "fri";
    case 6:
    default:
      return "sat";
  }
};

const dayLabel = (key) => {
  const map = {
    sat: "Saturday",
    sun: "Sunday",
    mon: "Monday",
    tue: "Tuesday",
    wed: "Wednesday",
    thu: "Thursday",
    fri: "Friday",
  };
  return map[key] || key;
};

const collegeOptions = [
  { value: "bis_cairo_boys", label: "BIS Cairo Boys" },
  { value: "bis_cairo_girls", label: "BIS Cairo Girls" },
  { value: "bis_assiut_girls", label: "BIS Assiut Girls" },
  { value: "bis_tafahna_girls", label: "BIS Tafahna Girls" },
];

const collegeLabel = (key) => {
  const found = collegeOptions.find((c) => c.value === key);
  return found?.label || key || "-";
};

const formatTimeForDB = (time) => {
  if (!time) return "";
  let [h] = time.split(":").map(Number);
  const ampm = h >= 12 ? "PM" : "AM";
  h = h % 12;
  if (h === 0) h = 12;
  return `${h}.${ampm}`;
};

const parseTimeToMinutes = (raw) => {
  if (!raw) return Number.POSITIVE_INFINITY;
  const value = String(raw).trim().toUpperCase();

  const hhmm = value.match(/^(\d{1,2}):(\d{2})(?::\d{2})?$/);
  if (hhmm) {
    const h = Number(hhmm[1]);
    const m = Number(hhmm[2]);
    return h * 60 + m;
  }

  const ampm = value.match(/^(\d{1,2})(?:([:.])(\d{2})?)?\s*(AM|PM)$/);
  if (ampm) {
    let h = Number(ampm[1]);
    const sep = ampm[2];
    const mm = ampm[3];
    const meridiem = ampm[4];
    if (sep === ":" && mm == null) return Number.POSITIVE_INFINITY;
    const m = Number(mm || 0);
    if (h === 12) h = 0;
    if (meridiem === "PM") h += 12;
    return h * 60 + m;
  }

  return Number.POSITIVE_INFINITY;
};

const scheduleOrderKey = (minutes) => {
  const dayStart = 6 * 60;
  const dayEnd = 17 * 60;
  if (minutes >= dayStart && minutes <= dayEnd) {
    return minutes - dayStart;
  }
  return 10000 + ((minutes - dayStart + 1440) % 1440);
};

const sortScheduleItems = (list) => {
  return [...list].sort((a, b) => {
    const aStart = parseTimeToMinutes(a.start_time);
    const bStart = parseTimeToMinutes(b.start_time);
    const byStart = scheduleOrderKey(aStart) - scheduleOrderKey(bStart);
    if (byStart !== 0) return byStart;

    const aEnd = parseTimeToMinutes(a.end_time);
    const bEnd = parseTimeToMinutes(b.end_time);
    const byEnd = aEnd - bEnd;
    if (byEnd !== 0) return byEnd;

    return (a.id || 0) - (b.id || 0);
  });
};

const groupFlagsFromEnabled = (enabled) => ({
  A: enabled.includes("A"),
  B: enabled.includes("B"),
  C: enabled.includes("C"),
  D: enabled.includes("D"),
});

const uniqueEnabledGroups = (enabled) => {
  const set = new Set(enabled.map((g) => String(g).trim().toUpperCase()));
  return ALL_GROUPS.filter((g) => set.has(g));
};

const extractApiErrorMessage = (error, fallback) => {
  const status = error?.response?.status;
  const detail = error?.response?.data?.detail;
  const message =
    (Array.isArray(detail) ? detail.join(", ") : detail) ||
    error?.response?.data?.message ||
    error?.message;
  return status ? `${fallback} (${status}): ${message || "Unknown error"}` : `${fallback}: ${message || "Unknown error"}`;
};

export default function Schedule() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [groupsLoading, setGroupsLoading] = useState(true);
  const [savingGroups, setSavingGroups] = useState(false);

  const [college, setCollege] = useState("bis_cairo_boys");
  const [day, setDay] = useState(dayKeyFromDate(new Date()));
  const [group, setGroup] = useState("A");
  const [studyYear, setStudyYear] = useState(1);

  const [enabledGroups, setEnabledGroups] = useState(["A"]);
  const [groupFlags, setGroupFlags] = useState(groupFlagsFromEnabled(["A"]));

  const [form, setForm] = useState({
    college: "bis_cairo_boys",
    day: dayKeyFromDate(new Date()),
    group: "A",
    study_year: 1,
    subject: "",
    start_time: "",
    end_time: "",
    place: "",
    type: "lecture",
  });

  const loadSchedule = async () => {
    setLoading(true);
    try {
      const res = await getSchedule(day, group, college, studyYear);
      const next = Array.isArray(res?.data?.items) ? res.data.items : [];
      setItems(sortScheduleItems(next));
    } catch (e) {
      console.error("Failed to load schedule", e);
      setItems([]);
    } finally {
      setLoading(false);
    }
  };

  const loadGroupSettings = async (targetCollege) => {
    setGroupsLoading(true);
    try {
      const res = await getScheduleGroups(targetCollege);
      const apiGroups = Array.isArray(res?.data?.groups) ? res.data.groups : ["A"];
      const normalized = uniqueEnabledGroups(apiGroups);
      const safeGroups = normalized.length ? normalized : ["A"];

      setEnabledGroups(safeGroups);
      setGroupFlags(groupFlagsFromEnabled(safeGroups));

      const safeCurrentGroup = safeGroups.includes(group) ? group : safeGroups[0];
      setGroup(safeCurrentGroup);
      setForm((prev) => ({
        ...prev,
        college: targetCollege,
        group: safeGroups.includes(prev.group) ? prev.group : safeGroups[0],
      }));
    } catch (e) {
      console.error("Failed to load group settings", e);
      setEnabledGroups(["A"]);
      setGroupFlags(groupFlagsFromEnabled(["A"]));
      setGroup("A");
      setForm((prev) => ({ ...prev, college: targetCollege, group: "A" }));
      alert(extractApiErrorMessage(e, "Failed to load group settings"));
    } finally {
      setGroupsLoading(false);
    }
  };

  useEffect(() => {
    loadGroupSettings(college);
  }, [college]);

  useEffect(() => {
    if (!groupsLoading) {
      loadSchedule();
    }
  }, [day, group, college, studyYear, groupsLoading]);

  useEffect(() => {
    setForm((prev) => ({
      ...prev,
      college,
      day,
      group,
      study_year: studyYear,
    }));
  }, [day, group, college, studyYear]);

  const submit = async () => {
    const payload = {
      college: form.college,
      day: form.day,
      group: form.group,
      study_year: form.study_year,
      subject: form.subject,
      subject_code: form.subject,
      start_time: formatTimeForDB(form.start_time),
      end_time: formatTimeForDB(form.end_time),
      place: form.place,
      type: form.type,
    };

    await addSchedule(payload);

    setForm({
      college,
      day,
      group,
      study_year: studyYear,
      subject: "",
      start_time: "",
      end_time: "",
      place: "",
      type: "lecture",
    });

    loadSchedule();
  };

  const remove = async (id) => {
    if (!window.confirm("Are you sure you want to delete this schedule item?")) return;
    await deleteSchedule(id);
    loadSchedule();
  };

  const toggleGroupFlag = (target) => {
    setGroupFlags((prev) => ({
      ...prev,
      [target]: !prev[target],
    }));
  };

  const saveGroupSettings = async () => {
    const selected = ALL_GROUPS.filter((g) => groupFlags[g]);
    if (!selected.length) {
      alert("Enable at least one group.");
      return;
    }

    setSavingGroups(true);
    try {
      await updateScheduleGroups({
        college,
        enabled_groups: selected,
      });

      const normalized = uniqueEnabledGroups(selected);
      setEnabledGroups(normalized);

      if (!normalized.includes(group)) {
        setGroup(normalized[0]);
      }
      setForm((prev) => ({
        ...prev,
        group: normalized.includes(prev.group) ? prev.group : normalized[0],
      }));

      await loadSchedule();
    } catch (e) {
      console.error("Failed to update group settings", e);
      alert(extractApiErrorMessage(e, "Failed to update group settings"));
    } finally {
      setSavingGroups(false);
    }
  };

  const enabledGroupOptions = useMemo(
    () => (enabledGroups.length ? enabledGroups : ["A"]),
    [enabledGroups],
  );

  if (loading || groupsLoading) return <div className="loading-card">Loading schedule...</div>;

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h1 className="page-title">Schedule</h1>
            <p className="page-subtitle">Create and manage class schedules.</p>
          </div>
          <div className="flex gap-3">
            <select
              className="select-modern"
              value={college}
              onChange={(e) => setCollege(e.target.value)}
            >
              {collegeOptions.map((c) => (
                <option key={c.value} value={c.value}>
                  {c.label}
                </option>
              ))}
            </select>

            <select
              className="select-modern"
              value={studyYear}
              onChange={(e) => setStudyYear(Number(e.target.value))}
            >
              {[1, 2, 3, 4].map((y) => (
                <option key={y} value={y}>
                  Year {y}
                </option>
              ))}
            </select>

            <select
              className="select-modern"
              value={day}
              onChange={(e) => setDay(e.target.value)}
            >
              <option value="sat">Saturday</option>
              <option value="sun">Sunday</option>
              <option value="mon">Monday</option>
              <option value="tue">Tuesday</option>
              <option value="wed">Wednesday</option>
              <option value="thu">Thursday</option>
              <option value="fri">Friday</option>
            </select>

            <select
              className="select-modern"
              value={group}
              onChange={(e) => setGroup(e.target.value)}
            >
              {enabledGroupOptions.map((g) => (
                <option key={g} value={g}>
                  Group {g}
                </option>
              ))}
            </select>
          </div>
        </div>
      </section>

      <section className="surface p-5">
        <div className="mb-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-slate-200 bg-slate-50 px-4 py-3">
          <div>
            <p className="text-sm font-semibold text-slate-700">
              Group activation for college: <span className="text-slate-900">{collegeLabel(college)}</span>
            </p>
            <p className="text-xs text-slate-500">Only enabled groups will appear in app and dashboard selectors.</p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            {ALL_GROUPS.map((g) => {
              const active = !!groupFlags[g];
              return (
                <button
                  key={g}
                  type="button"
                  onClick={() => toggleGroupFlag(g)}
                  className={`rounded-lg border px-3 py-2 text-sm font-semibold transition ${
                    active
                      ? "border-teal-300 bg-teal-50 text-teal-700"
                      : "border-slate-200 bg-white text-slate-600"
                  }`}
                >
                  Group {g} {active ? "ON" : "OFF"}
                </button>
              );
            })}
            <button
              type="button"
              onClick={saveGroupSettings}
              disabled={savingGroups}
              className="btn-primary"
            >
              {savingGroups ? "Saving..." : "Save Activation"}
            </button>
          </div>
        </div>

        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
          <select
            className="select-modern"
            value={form.college}
            onChange={(e) => setForm({ ...form, college: e.target.value })}
          >
            {collegeOptions.map((c) => (
              <option key={c.value} value={c.value}>
                {c.label}
              </option>
            ))}
          </select>

          <select
            className="select-modern"
            value={form.day}
            onChange={(e) => setForm({ ...form, day: e.target.value })}
          >
            <option value="sat">Saturday</option>
            <option value="sun">Sunday</option>
            <option value="mon">Monday</option>
            <option value="tue">Tuesday</option>
            <option value="wed">Wednesday</option>
            <option value="thu">Thursday</option>
            <option value="fri">Friday</option>
          </select>

          <select
            className="select-modern"
            value={form.study_year || 1}
            onChange={(e) => setForm({ ...form, study_year: Number(e.target.value) })}
          >
            {[1, 2, 3, 4].map((y) => (
              <option key={y} value={y}>
                Year {y}
              </option>
            ))}
          </select>

          <select
            className="select-modern"
            value={form.group}
            onChange={(e) => setForm({ ...form, group: e.target.value })}
          >
            {enabledGroupOptions.map((g) => (
              <option key={g} value={g}>
                Group {g}
              </option>
            ))}
          </select>

          <input
            className="input-modern"
            placeholder="Subject"
            value={form.subject}
            onChange={(e) => setForm({ ...form, subject: e.target.value })}
          />

          <input
            className="input-modern"
            placeholder="Place"
            value={form.place}
            onChange={(e) => setForm({ ...form, place: e.target.value })}
          />

          <input
            type="time"
            className="input-modern"
            value={form.start_time}
            onChange={(e) => setForm({ ...form, start_time: e.target.value })}
          />

          <input
            type="time"
            className="input-modern"
            value={form.end_time}
            onChange={(e) => setForm({ ...form, end_time: e.target.value })}
          />

          <select
            className="select-modern"
            value={form.type}
            onChange={(e) => setForm({ ...form, type: e.target.value })}
          >
            <option value="lecture">Lecture</option>
            <option value="lab">Lab</option>
            <option value="workshop">Workshop</option>
          </select>

          <button onClick={submit} className="btn-primary">
            Add Item
          </button>
        </div>
      </section>

      <div className="table-shell">
        <table className="table-modern">
          <thead>
            <tr>
              <th>Day</th>
              <th>Group</th>
              <th>College</th>
              <th>Year</th>
              <th>Subject</th>
              <th>Subject Code</th>
              <th>Time</th>
              <th>Place</th>
              <th>Type</th>
              <th>Control</th>
            </tr>
          </thead>
          <tbody>
            {items.map((i) => (
              <tr key={i.id}>
                <td>{dayLabel(i.day)}</td>
                <td>{i.group}</td>
                <td>{collegeLabel(i.college)}</td>
                <td>{i.study_year || 1}</td>
                <td className="font-semibold text-slate-800">{i.subject}</td>
                <td>{i.subject_code || "-"}</td>
                <td>
                  {i.start_time} - {i.end_time}
                </td>
                <td>{i.place}</td>
                <td>
                  <span className="badge">{i.type}</span>
                </td>
                <td>
                  <button onClick={() => remove(i.id)} className="btn-danger">
                    Delete
                  </button>
                </td>
              </tr>
            ))}

            {items.length === 0 && (
              <tr>
                <td colSpan="10" className="px-4 py-8 text-center text-slate-500">
                  No schedule items.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
