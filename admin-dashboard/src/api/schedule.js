import api from "./axios";

// جلب الجدول
export const getSchedule = (day, group, college, studyYear) => {
  return api.get("/schedule", {
    params: {
      day,
      group,
      college,
      study_year: studyYear,
    },
  });
};

// إضافة عنصر جدول
export const addSchedule = (data) => {
  return api.post("/schedule", data);
};

export const deleteSchedule = (id) => {
  return api.delete(`/schedule/${id}`);
};

export const getScheduleGroups = (college) => {
  return api.get("/admin/schedule/groups", {
    params: { college },
  });
};

export const updateScheduleGroups = ({ college, enabled_groups }) => {
  return api.post("/admin/schedule/groups", {
    college,
    enabled_groups,
  });
};
