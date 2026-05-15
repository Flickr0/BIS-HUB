import axios from "./axios";

// جلب كل الصبات
export const getForumSubs = () =>
  axios.get("/forum/subs");

// إضافة صب
export const addForumSub = (subject_name) =>
  axios.post("/admin/forum/sub/add", {
    subject_name,
  });

// حذف صب
export const deleteForumSub = (id) =>
  axios.delete(`/admin/forum/sub/${id}`);
