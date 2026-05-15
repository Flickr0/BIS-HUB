import api from "./axios";

export const getSubjects = (year, term) =>
  api.get("/study/subjects", {
    params: { year, term },
  });

export const deleteSubject = (id) =>
  api.delete(`/admin/study/subject/${id}`);
