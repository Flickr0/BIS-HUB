import api from "./axios";

export const login = async (data) => {
  const res = await api.post("/auth/login", data);
  localStorage.setItem("token", res.data.access_token);
  localStorage.setItem("admin_user", JSON.stringify(res.data.user || {}));
  return res.data;
};

export const logout = () => {
  localStorage.removeItem("token");
  localStorage.removeItem("admin_user");
};

export const getStoredUser = () => {
  const raw = localStorage.getItem("admin_user");
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch (_) {
    return null;
  }
};
