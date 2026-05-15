import http from "k6/http";
import { sleep, check } from "k6";

const BASE = "https://youssef3254-flicker-api.hf.space";

export const options = {
  scenarios: {
    onboarding: {
      executor: "ramping-vus",
      startVUs: 1,
      stages: [
        { duration: "2m", target: 10 },
        { duration: "2m", target: 20 },
        { duration: "2m", target: 30 },
        { duration: "2m", target: 40 },
      ],
    },
  },
};

function think(min, max) {
  sleep(Math.random() * (max - min) + min);
}

function randomId() {
  return String(Math.floor(Math.random() * 90000000) + 10000000);
}

export default function () {

  const university_id = randomId();

  // ========= REGISTER =========
  let register = http.post(
    `${BASE}/auth/register`,
    JSON.stringify({
      university_id: university_id,
      name: "Test User",
      avatar: "male",
      password: "123456",
    }),
    { headers: { "Content-Type": "application/json" } }
  );

  check(register, {
    "register ok": r => r.status === 200 || r.status === 201,
  });

  think(2,5);

  // ========= LOGIN =========
  let login = http.post(
    `${BASE}/auth/login`,
    JSON.stringify({
      university_id: university_id,
      password: "123456",
    }),
    { headers: { "Content-Type": "application/json" } }
  );

  check(login, { "login ok": r => r.status === 200 });

  let token = login.json("access_token");

  let auth = {
    headers: { Authorization: `Bearer ${token}` },
  };

  think(2,4);

  // ========= FIRST APP USAGE =========
  http.get(`${BASE}/auth/me`, auth);
  think(1,3);

  http.get(`${BASE}/study/subjects?year=1&term=1`, auth);
  think(2,5);

  http.get(`${BASE}/notes`, auth);
  think(3,7);

  http.get(`${BASE}/forum/subs`, auth);
  think(3,6);

  http.get(`${BASE}/forum/posts?sub_id=1`, auth);
  think(4,8);

  http.get(`${BASE}/forum/comments?post_id=1`, auth);

  if (Math.random() > 0.6) {
    http.post(`${BASE}/forum/join?sub_id=1`, null, auth);
  }

  think(5,10);

  http.get(`${BASE}/notifications`, auth);
}
