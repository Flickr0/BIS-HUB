import api from "./axios";

const PAGE_SIZE = 50;

// get all notes
export const getNotes = async () => {
  // WHY: Keep legacy consumers working after backend pagination rollout.
  const first = await api.get("/notes", {
    params: { page: 1, page_size: PAGE_SIZE },
  });
  const payload = first.data;
  if (Array.isArray(payload)) return first;
  if (!payload || !Array.isArray(payload.items)) {
    return { data: [] };
  }

  const all = [...payload.items];
  const totalCount = Number(payload.total_count ?? all.length);
  let page = 1;

  while (all.length < totalCount) {
    page += 1;
    const res = await api.get("/notes", {
      params: { page, page_size: PAGE_SIZE },
    });
    const nextPayload = res.data;
    if (!nextPayload || !Array.isArray(nextPayload.items) || nextPayload.items.length === 0) {
      break;
    }
    all.push(...nextPayload.items);
    if (nextPayload.items.length < PAGE_SIZE) break;
  }

  return { data: all };
};

// add new note
export const addNote = (data) =>
  api.post("/admin/notes/add", data);

// DELETE NOTE (المسح الحقيقي)
export const deleteNote = (id) =>
  api.delete(`/admin/notes/${id}`);
