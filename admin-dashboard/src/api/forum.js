import api from "./axios";

// جلب الصبات
export const getForumSubs = () =>
  api.get("/forum/subs");

// إضافة Sub
export const addForumSub = (subject_name) =>
  api.post("/admin/forum/sub/add", { subject_name });

// مسح Sub
export const deleteForumSub = (id) =>
  api.delete(`/admin/forum/sub/${id}`);
