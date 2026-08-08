import api from "./axios";

export const getDashboardStats = () =>
  api.get("/admin/dashboard/stats");

export const getDashboardAnalytics = () =>
  api.get("/admin/dashboard/analytics");
