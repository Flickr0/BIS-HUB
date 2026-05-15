import api from "./axios";

/* ================= SUBJECTS ================= */

export const getSubjects = (year, term) => {
  return api.get("/study/subjects", {
    params: { year, term },
  });
};

export const getAllSubjects = async () => {
  try {
    const res = await api.get("/study/subjects/all");
    const data = Array.isArray(res.data) ? res.data : [];
    return data.sort((a, b) => {
      if (a.year !== b.year) return a.year - b.year;
      if (a.term !== b.term) return a.term - b.term;
      return String(a.name || "").localeCompare(String(b.name || ""));
    });
  } catch (err) {
    // Fallback: load sequentially to avoid a burst of parallel DB connections.
    const years = [1, 2, 3, 4];
    const terms = [1, 2];
    const items = [];

    for (const year of years) {
      for (const term of terms) {
        // eslint-disable-next-line no-await-in-loop
        const res = await getSubjects(year, term);
        const chunk = (res.data || []).map((s) => ({
          ...s,
          year,
          term,
        }));
        items.push(...chunk);
      }
    }

    return items.sort((a, b) => {
      if (a.year !== b.year) return a.year - b.year;
      if (a.term !== b.term) return a.term - b.term;
      return String(a.name || "").localeCompare(String(b.name || ""));
    });
  }
};

export const addSubject = (data) => {
  return api.post("/admin/study/subject/add", data);
};

// ✅ الجديد
export const deleteSubject = (subjectId) => {
  return api.delete(`/admin/study/subject/${subjectId}`);
};

/* ================= FILES (LINK BASED) ================= */

// إضافة ملف كرابط
export const addFile = (data) => {
  return api.post("/admin/study/file/add", {
    subject_id: data.subject_id,
    title: data.title,
    drive_url: data.drive_url,
  });
};

// جلب ملفات مادة
export const getFiles = (subjectId) => {
  return api.get("/study/files", {
    params: { subject_id: subjectId },
  });
};

// حذف ملف
export const deleteFile = (fileId) => {
  return api.delete(`/admin/study/file/${fileId}`);
};
