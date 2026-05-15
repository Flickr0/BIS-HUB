import axios from "./axios";

export const sendNotification = (data) =>
  axios.post("/admin/notify", data);

const PAGE_SIZE = 50;

export const getNotifications = async () => {
  // WHY: Preserve existing UI list behavior while backend uses pagination.
  const first = await axios.get("/admin/notifications", {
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
    const res = await axios.get("/admin/notifications", {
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

export const deleteNotification = (id) =>
  axios.delete(`/admin/notifications/${id}`);

export const markAsRead = (id) =>
  axios.post("/notifications/read", null, {
    params: { notification_id: id },
  });

export const sendPopupMessage = (data) =>
  axios.post("/admin/popup-messages", data);

export const getPopupMessages = async () => {
  const first = await axios.get("/admin/popup-messages", {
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
    const res = await axios.get("/admin/popup-messages", {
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
