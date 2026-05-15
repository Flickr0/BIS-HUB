import { useEffect, useState } from "react";
import axios from "../api/axios";

export default function Forum() {
  const [subs, setSubs] = useState([]);
  const [posts, setPosts] = useState([]);
  const [comments, setComments] = useState([]);

  const [selectedSub, setSelectedSub] = useState("");
  const [selectedPost, setSelectedPost] = useState(null);

  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [comment, setComment] = useState("");

  const loadSubs = async () => {
    const res = await axios.get("/forum/subs");
    setSubs(res.data);
  };

  const loadPosts = async (subId) => {
    setSelectedPost(null);
    setComments([]);
    const res = await axios.get(`/forum/posts?sub_id=${subId}`);
    setPosts(res.data);
  };

  const loadComments = async (postId) => {
    const res = await axios.get(`/forum/comments?post_id=${postId}`);
    setComments(res.data);
  };

  useEffect(() => {
    loadSubs();
  }, []);

  const createPost = async () => {
    if (!selectedSub || !title || !body) return alert("Please complete all post fields");

    await axios.post("/forum/posts", {
      sub_id: selectedSub,
      title,
      body,
    });

    setTitle("");
    setBody("");
    loadPosts(selectedSub);
  };

  const addComment = async () => {
    if (!comment || !selectedPost) return;

    await axios.post("/forum/comments", {
      post_id: selectedPost.id,
      body: comment,
    });

    setComment("");
    loadComments(selectedPost.id);
  };

  const upvote = async (id) => {
    await axios.post(`/forum/upvote?post_id=${id}`);
    loadPosts(selectedSub);
  };

  const deletePost = async (id) => {
    if (!window.confirm("Delete this post?")) return;
    await axios.delete(`/admin/forum/posts/${id}`);
    loadPosts(selectedSub);
  };

  const deleteComment = async (id) => {
    if (!window.confirm("Delete this comment?")) return;
    await axios.delete(`/admin/forum/comments/${id}`);
    loadComments(selectedPost.id);
  };

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Forum</h1>
          <p className="page-subtitle">Moderate subjects, posts, and comments.</p>
        </div>
      </section>

      <section className="surface p-5">
        <label className="mb-2 block text-sm font-semibold text-slate-700">Forum subject</label>
        <select
          className="select-modern"
          value={selectedSub}
          onChange={(e) => {
            setSelectedSub(e.target.value);
            loadPosts(e.target.value);
          }}
        >
          <option value="">Select subject</option>
          {subs.map((s) => (
            <option key={s.id} value={s.id}>
              {s.subject_name}
            </option>
          ))}
        </select>
      </section>

      {selectedSub && (
        <section className="surface p-5 space-y-3">
          <h2 className="text-lg font-bold text-slate-900">Create new post</h2>
          <input
            className="input-modern"
            placeholder="Post title"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
          />
          <textarea
            className="textarea-modern min-h-28"
            placeholder="Post body"
            value={body}
            onChange={(e) => setBody(e.target.value)}
          />
          <button onClick={createPost} className="btn-primary">
            Publish post
          </button>
        </section>
      )}

      <section className="grid gap-4 lg:grid-cols-[1.45fr,1fr]">
        <div className="space-y-4">
          {posts.map((p) => (
            <article key={p.id} className="surface p-5">
              <div className="mb-2 flex flex-wrap items-start justify-between gap-2">
                <h3 className="text-lg font-bold text-slate-900">{p.title}</h3>
                <button onClick={() => deletePost(p.id)} className="btn-danger">
                  Delete
                </button>
              </div>

              <p className="text-sm leading-6 text-slate-600">{p.body}</p>

              <div className="mt-4 flex flex-wrap items-center gap-2 text-xs">
                <span className="badge">{p.user_name}</span>
                <span className="badge border-sky-200 bg-sky-50 text-sky-700">
                  {p.upvotes} upvotes
                </span>
              </div>

              <div className="mt-4 flex flex-wrap gap-2">
                <button onClick={() => upvote(p.id)} className="btn-secondary">
                  Upvote
                </button>
                <button
                  onClick={() => {
                    setSelectedPost(p);
                    loadComments(p.id);
                  }}
                  className="btn-primary"
                >
                  View comments
                </button>
              </div>
            </article>
          ))}

          {posts.length === 0 && (
            <div className="surface p-8 text-center text-sm text-slate-500">
              No posts in this subject yet.
            </div>
          )}
        </div>

        <aside className="surface p-5">
          <h3 className="text-lg font-bold text-slate-900">Comments</h3>

          {!selectedPost && (
            <p className="mt-3 text-sm text-slate-500">Choose a post to manage its comments.</p>
          )}

          {selectedPost && (
            <>
              <p className="mt-2 text-xs text-slate-500">Selected post</p>
              <p className="mb-4 text-sm font-semibold text-slate-800">{selectedPost.title}</p>

              <div className="max-h-[360px] space-y-2 overflow-auto pr-1">
                {comments.map((c) => (
                  <div key={c.id} className="rounded-xl border border-slate-200 bg-slate-50 p-3">
                    <div className="mb-2 text-xs font-semibold text-slate-500">{c.user_name}</div>
                    <p className="text-sm text-slate-700">{c.body}</p>
                    <button
                      onClick={() => deleteComment(c.id)}
                      className="mt-2 text-xs font-semibold text-red-600"
                    >
                      Delete comment
                    </button>
                  </div>
                ))}

                {comments.length === 0 && (
                  <div className="rounded-xl border border-dashed border-slate-200 p-4 text-center text-sm text-slate-500">
                    No comments yet.
                  </div>
                )}
              </div>

              <div className="mt-4 flex gap-2">
                <input
                  className="input-modern"
                  placeholder="Write a comment"
                  value={comment}
                  onChange={(e) => setComment(e.target.value)}
                />
                <button onClick={addComment} className="btn-primary whitespace-nowrap">
                  Send
                </button>
              </div>
            </>
          )}
        </aside>
      </section>
    </div>
  );
}
