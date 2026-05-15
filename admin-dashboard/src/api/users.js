import api from "./axios";

export const getUsers = () => api.get("/admin/users");

export const makeAdmin = (userId) =>
  api.post(`/admin/users/make-admin?target_user_id=${userId}`);

export const removeAdmin = (userId) =>
  api.post(`/admin/users/remove-admin?target_user_id=${userId}`);
