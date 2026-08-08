import urllib.request
from dotenv import load_dotenv
load_dotenv()

# ... rest of imports
from fastapi import FastAPI, Depends, HTTPException, Header, Query, UploadFile, File, Request
from fastapi.staticfiles import StaticFiles
from fastapi.responses import JSONResponse, StreamingResponse
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session, joinedload
from passlib.context import CryptContext
from jose import jwt
from datetime import datetime, timezone, timedelta
import time
import os
import re
import json
import tempfile
from pathlib import Path
from typing import Optional
import openpyxl
from sqlalchemy import text, func
from urllib.parse import urlparse
from fastapi import Body
from typing import Optional
from database import SessionLocal, engine, Base
from models import (
    User, StudySubject, StudyFile,
    Note, NoteOrder,
    ForumSub, ForumPost, ForumComment, ForumPostVote, ForumMember,
    Notification,
    Announcement, UserSeenAnnouncement, CreateAnnouncementRequest,
    UserActivity,
)
from admin_panel import setup_admin
import time, secrets, hashlib
from fastapi import Header

from models import (
    UpdateProfileRequest,
    ForgotPasswordRequest,
    VerifyOtpRequest,
    ResetPasswordRequest,
    AddScheduleItemRequest
)
import asyncio
import threading
from concurrent.futures import ThreadPoolExecutor
semaphore = asyncio.Semaphore(8)
notification_streams: dict[int, set[asyncio.Queue]] = {}
popup_message_streams: dict[int, set[asyncio.Queue]] = {}
_analytics_pool = ThreadPoolExecutor(max_workers=2, thread_name_prefix="analytics")
import os
os.environ["PYTHONUNBUFFERED"] = "1"

from fastapi import FastAPI

# WHY: Keep a single FastAPI app instance to avoid duplicated route registration.
app = FastAPI(
    title="Al-Azhar BIS App API",
)


# ── Activity tracking (fire-and-forget, zero impact on request latency) ──
# Simple path → action map. Query-param gating happens inside _resolve_action.
_activity_action_map = {
    "/study/subjects": "study_view",
    "/study/files": "study_view",
    "/forum/posts": "forum_view",
    "/notes": "notes_view",
    "/auth/login": "login",
}

def _resolve_action(path: str, query_params: dict) -> str | None:
    base = _activity_action_map.get(path)
    if not base:
        return None

    # Study: only count when user picks a specific year (actual browsing), not /all or bg lookups
    if base == "study_view":
        if path == "/study/subjects":
            # Must have year AND term — means user selected a filter
            has_year = query_params.get("year")
            has_term = query_params.get("term")
            if has_year and has_term:
                return "study_view"
            return None
        if path == "/study/files":
            # Must have subject_id — means user opened a specific subject's files
            if query_params.get("subject_id"):
                return "study_view"
            return None

    # Forum: only count when entering a specific sub (sub_id present), not the subs list
    if base == "forum_view":
        if query_params.get("sub_id"):
            return "forum_view"
        return None

    return base


def _track_activity_sync(user_id: int, action: str):
    db = SessionLocal()
    try:
        # Skip admins — they skew analytics
        is_admin = db.query(User.is_admin).filter(User.id == user_id).scalar()
        if is_admin:
            return
        db.add(UserActivity(user_id=user_id, action=action))
        db.commit()
    except Exception:
        db.rollback()
    finally:
        db.close()


@app.middleware("http")
async def track_user_activity(request: Request, call_next):
    response = await call_next(request)
    # Fire-and-forget: track in background thread pool, never block the response
    try:
        path = request.url.path.rstrip("/")
        action = _resolve_action(path, dict(request.query_params))
        if action:
            user_id = _resolve_user_id_from_request(request)
            if user_id:
                _analytics_pool.submit(_track_activity_sync, user_id, action)
    except Exception:
        pass
    return response


def _resolve_user_id_from_request(request: Request) -> int | None:
    token = (request.headers.get("authorization") or "").replace("Bearer ", "").strip()
    if not token:
        return None
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return int(payload.get("sub") or 0) or None
    except Exception:
        return None


# ---------- Create tables ----------
@app.on_event("startup")
def startup():
    # Schema changes are intentionally not executed during application startup.
    # Run `python run_migrations.py` from the backend directory during deploys.
    return


def ensure_popup_messages_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    ALTER TABLE notifications
                    ADD COLUMN IF NOT EXISTS type TEXT NOT NULL DEFAULT 'notification'
                    """
                )
            )
            conn.execute(
                text(
                    """
                    ALTER TABLE notifications
                    ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'unread'
                    """
                )
            )
            conn.execute(
                text(
                    """
                    ALTER TABLE notifications
                    ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ
                    """
                )
            )
            conn.execute(
                text(
                    """
                    UPDATE notifications
                    SET status = CASE WHEN is_read THEN 'read' ELSE 'unread' END
                    WHERE status IS NULL OR status = ''
                    """
                )
            )
            return

        cols = conn.execute(text("PRAGMA table_info('notifications')")).fetchall()
        col_names = {row[1] for row in cols}
        if "type" not in col_names:
            conn.execute(
                text(
                    "ALTER TABLE notifications ADD COLUMN type TEXT NOT NULL DEFAULT 'notification'"
                )
            )
        if "status" not in col_names:
            conn.execute(
                text(
                    "ALTER TABLE notifications ADD COLUMN status TEXT NOT NULL DEFAULT 'unread'"
                )
            )
        if "expires_at" not in col_names:
            conn.execute(text("ALTER TABLE notifications ADD COLUMN expires_at TIMESTAMP"))


def ensure_announcements_link_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    ALTER TABLE announcements
                    ADD COLUMN IF NOT EXISTS link_url TEXT
                    """
                )
            )
            conn.execute(
                text(
                    """
                    ALTER TABLE announcements
                    ADD COLUMN IF NOT EXISTS link_label TEXT
                    """
                )
            )
            return

        cols = conn.execute(text("PRAGMA table_info('announcements')")).fetchall()
        col_names = {row[1] for row in cols}
        if "link_url" not in col_names:
            conn.execute(text("ALTER TABLE announcements ADD COLUMN link_url TEXT"))
        if "link_label" not in col_names:
            conn.execute(text("ALTER TABLE announcements ADD COLUMN link_label TEXT"))


def ensure_schedule_data_normalized():
    """
    Legacy data fix:
    - Old schedule rows may store day/group/college in different formats (e.g. "Saturday", "a", "Group A").
    - New rows are normalized on insert, so they show up, while legacy ones don't match filters.

    This normalizes existing rows to current keys:
    - day: sat/sun/mon/tue/wed/thu/fri
    - group: A/B/C/D
    - college: one of COLLEGE_OPTIONS keys (fallback to DEFAULT_COLLEGE)
    """
    dialect = engine.dialect.name
    with engine.begin() as conn:
        try:
            if dialect == "postgresql":
                conn.execute(
                    text(
                        """
                        UPDATE schedules
                        SET "group" = CASE
                            WHEN "group" IS NULL OR TRIM("group") = '' THEN 'A'
                            WHEN UPPER(TRIM("group")) LIKE 'GROUP %' THEN RIGHT(UPPER(TRIM("group")), 1)
                            ELSE UPPER(TRIM("group"))
                        END
                        """
                    )
                )

                conn.execute(
                    text(
                        """
                        UPDATE schedules
                        SET day = CASE
                            WHEN day IS NULL OR TRIM(day) = '' THEN 'sat'
                            WHEN day LIKE '%السبت%' THEN 'sat'
                            WHEN day LIKE '%الأحد%' OR day LIKE '%الاحد%' THEN 'sun'
                            WHEN day LIKE '%الإثنين%' OR day LIKE '%الاثنين%' THEN 'mon'
                            WHEN day LIKE '%الثلاثاء%' THEN 'tue'
                            WHEN day LIKE '%الأربعاء%' OR day LIKE '%الاربعاء%' THEN 'wed'
                            WHEN day LIKE '%الخميس%' THEN 'thu'
                            WHEN day LIKE '%الجمعة%' THEN 'fri'
                            WHEN LOWER(TRIM(day)) IN ('6', 'sat', 'saturday') THEN 'sat'
                            WHEN LOWER(TRIM(day)) IN ('0', 'sun', 'sunday') THEN 'sun'
                            WHEN LOWER(TRIM(day)) IN ('1', 'mon', 'monday') THEN 'mon'
                            WHEN LOWER(TRIM(day)) IN ('2', 'tue', 'tues', 'tuesday') THEN 'tue'
                            WHEN LOWER(TRIM(day)) IN ('3', 'wed', 'wednesday') THEN 'wed'
                            WHEN LOWER(TRIM(day)) IN ('4', 'thu', 'thur', 'thurs', 'thursday') THEN 'thu'
                            WHEN LOWER(TRIM(day)) IN ('5', 'fri', 'friday') THEN 'fri'
                            ELSE LOWER(TRIM(day))
                        END
                        """
                    )
                )

                conn.execute(
                    text(
                        """
                        UPDATE schedules
                        SET college = CASE
                            WHEN college IS NULL OR TRIM(college) = '' THEN :default_college
                            WHEN LOWER(TRIM(college)) IN ('bis_cairo_boys') THEN 'bis_cairo_boys'
                            WHEN LOWER(TRIM(college)) IN ('bis_cairo_girls') THEN 'bis_cairo_girls'
                            WHEN LOWER(TRIM(college)) IN ('bis_assiut_girls') THEN 'bis_assiut_girls'
                            WHEN LOWER(TRIM(college)) IN ('bis_tafahna_girls') THEN 'bis_tafahna_girls'
                            WHEN LOWER(college) LIKE '%cairo%' AND LOWER(college) LIKE '%boys%' THEN 'bis_cairo_boys'
                            WHEN LOWER(college) LIKE '%cairo%' AND LOWER(college) LIKE '%girls%' THEN 'bis_cairo_girls'
                            WHEN LOWER(college) LIKE '%assiut%' THEN 'bis_assiut_girls'
                            WHEN LOWER(college) LIKE '%tafahna%' THEN 'bis_tafahna_girls'
                            WHEN college LIKE '%القاهرة%' AND college LIKE '%بنين%' THEN 'bis_cairo_boys'
                            WHEN college LIKE '%القاهرة%' AND college LIKE '%بنات%' THEN 'bis_cairo_girls'
                            WHEN college LIKE '%أسيوط%' OR college LIKE '%اسيوط%' THEN 'bis_assiut_girls'
                            WHEN college LIKE '%تفهنة%' OR college LIKE '%تفاهنا%' THEN 'bis_tafahna_girls'
                            ELSE :default_college
                        END
                        """
                    ),
                    {"default_college": DEFAULT_COLLEGE},
                )

                return

            # SQLite / others (use SQL functions available in sqlite)
            conn.execute(
                text(
                    """
                    UPDATE schedules
                    SET "group" = CASE
                        WHEN "group" IS NULL OR TRIM("group") = '' THEN 'A'
                        WHEN UPPER(TRIM("group")) LIKE 'GROUP %' THEN SUBSTR(UPPER(TRIM("group")), -1)
                        ELSE UPPER(TRIM("group"))
                    END
                    """
                )
            )

            conn.execute(
                text(
                    """
                    UPDATE schedules
                    SET day = CASE
                        WHEN day IS NULL OR TRIM(day) = '' THEN 'sat'
                        WHEN day LIKE '%السبت%' THEN 'sat'
                        WHEN day LIKE '%الأحد%' OR day LIKE '%الاحد%' THEN 'sun'
                        WHEN day LIKE '%الإثنين%' OR day LIKE '%الاثنين%' THEN 'mon'
                        WHEN day LIKE '%الثلاثاء%' THEN 'tue'
                        WHEN day LIKE '%الأربعاء%' OR day LIKE '%الاربعاء%' THEN 'wed'
                        WHEN day LIKE '%الخميس%' THEN 'thu'
                        WHEN day LIKE '%الجمعة%' THEN 'fri'
                        WHEN LOWER(TRIM(day)) IN ('6', 'sat', 'saturday') THEN 'sat'
                        WHEN LOWER(TRIM(day)) IN ('0', 'sun', 'sunday') THEN 'sun'
                        WHEN LOWER(TRIM(day)) IN ('1', 'mon', 'monday') THEN 'mon'
                        WHEN LOWER(TRIM(day)) IN ('2', 'tue', 'tues', 'tuesday') THEN 'tue'
                        WHEN LOWER(TRIM(day)) IN ('3', 'wed', 'wednesday') THEN 'wed'
                        WHEN LOWER(TRIM(day)) IN ('4', 'thu', 'thur', 'thurs', 'thursday') THEN 'thu'
                        WHEN LOWER(TRIM(day)) IN ('5', 'fri', 'friday') THEN 'fri'
                        ELSE LOWER(TRIM(day))
                    END
                    """
                )
            )

            conn.execute(
                text(
                    """
                    UPDATE schedules
                    SET college = CASE
                        WHEN college IS NULL OR TRIM(college) = '' THEN :default_college
                        WHEN LOWER(TRIM(college)) IN ('bis_cairo_boys') THEN 'bis_cairo_boys'
                        WHEN LOWER(TRIM(college)) IN ('bis_cairo_girls') THEN 'bis_cairo_girls'
                        WHEN LOWER(TRIM(college)) IN ('bis_assiut_girls') THEN 'bis_assiut_girls'
                        WHEN LOWER(TRIM(college)) IN ('bis_tafahna_girls') THEN 'bis_tafahna_girls'
                        WHEN LOWER(college) LIKE '%cairo%' AND LOWER(college) LIKE '%boys%' THEN 'bis_cairo_boys'
                        WHEN LOWER(college) LIKE '%cairo%' AND LOWER(college) LIKE '%girls%' THEN 'bis_cairo_girls'
                        WHEN LOWER(college) LIKE '%assiut%' THEN 'bis_assiut_girls'
                        WHEN LOWER(college) LIKE '%tafahna%' THEN 'bis_tafahna_girls'
                        WHEN college LIKE '%القاهرة%' AND college LIKE '%بنين%' THEN 'bis_cairo_boys'
                        WHEN college LIKE '%القاهرة%' AND college LIKE '%بنات%' THEN 'bis_cairo_girls'
                        WHEN college LIKE '%أسيوط%' OR college LIKE '%اسيوط%' THEN 'bis_assiut_girls'
                        WHEN college LIKE '%تفهنة%' OR college LIKE '%تفاهنا%' THEN 'bis_tafahna_girls'
                        ELSE :default_college
                    END
                    """
                ),
                {"default_college": DEFAULT_COLLEGE},
            )
        except Exception:
            # Don't block server startup due to best-effort normalization.
            return


def ensure_user_seen_announcements_schema():
    """
    Fix legacy Postgres schema where `user_seen_announcements.announcement_id`
    was created as UUID while `announcements.id` is BIGINT.

    This mismatch causes `/announcements/me` to 500 with:
    "operator does not exist: uuid = integer".

    Safe to drop: this table only tracks "seen" state.
    """
    dialect = engine.dialect.name
    if dialect != "postgresql":
        return

    with engine.begin() as conn:
        row = conn.execute(
            text(
                """
                select data_type, udt_name
                from information_schema.columns
                where table_schema = 'public'
                  and table_name = 'user_seen_announcements'
                  and column_name = 'announcement_id'
                """
            )
        ).first()

        if not row:
            # Table missing: let SQLAlchemy create it or create manually below.
            conn.execute(
                text(
                    """
                    CREATE TABLE IF NOT EXISTS user_seen_announcements (
                        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                        announcement_id BIGINT NOT NULL REFERENCES announcements(id) ON DELETE CASCADE,
                        seen_at TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
                        PRIMARY KEY (user_id, announcement_id)
                    )
                    """
                )
            )
            conn.execute(
                text(
                    """
                    CREATE INDEX IF NOT EXISTS ix_user_seen_announcements_seen_at
                    ON user_seen_announcements (seen_at)
                    """
                )
            )
            return

        data_type, udt_name = row[0], row[1]
        is_uuid = (data_type == "uuid") or (udt_name == "uuid")
        if not is_uuid:
            return

        # Drop + recreate with correct types.
        conn.execute(text("DROP TABLE IF EXISTS user_seen_announcements CASCADE"))
        conn.execute(
            text(
                """
                CREATE TABLE user_seen_announcements (
                    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                    announcement_id BIGINT NOT NULL REFERENCES announcements(id) ON DELETE CASCADE,
                    seen_at TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
                    PRIMARY KEY (user_id, announcement_id)
                )
                """
            )
        )
        conn.execute(
            text(
                """
                CREATE INDEX IF NOT EXISTS ix_user_seen_announcements_seen_at
                ON user_seen_announcements (seen_at)
                """
            )
        )

def ensure_forum_member_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    ALTER TABLE forum_members
                    ADD COLUMN IF NOT EXISTS is_sub_admin BOOLEAN NOT NULL DEFAULT FALSE
                    """
                )
            )
            return

        if dialect == "sqlite":
            cols = conn.execute(text("PRAGMA table_info('forum_members')")).fetchall()
            col_names = {row[1] for row in cols}
            if "is_sub_admin" not in col_names:
                conn.execute(
                    text(
                        """
                        ALTER TABLE forum_members
                        ADD COLUMN is_sub_admin INTEGER NOT NULL DEFAULT 0
                        """
                    )
                )
            return

        cols = conn.execute(text("PRAGMA table_info('forum_members')")).fetchall()
        col_names = {row[1] for row in cols}
        if "is_sub_admin" not in col_names:
            conn.execute(
                text(
                    """
                    ALTER TABLE forum_members
                    ADD COLUMN is_sub_admin BOOLEAN NOT NULL DEFAULT 0
                    """
                )
            )


def ensure_user_profile_schema():
    # Deprecated: schema migrations must not run from the API process.
    # Use `python run_migrations.py` from the backend directory instead.
    return

def ensure_user_privacy_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    ALTER TABLE users
                    ADD COLUMN IF NOT EXISTS hide_private_info BOOLEAN NOT NULL DEFAULT FALSE
                    """
                )
            )
            return

        cols = conn.execute(text("PRAGMA table_info('users')")).fetchall()
        col_names = {row[1] for row in cols}
        if "hide_private_info" not in col_names:
            conn.execute(
                text(
                    """
                    ALTER TABLE users
                    ADD COLUMN hide_private_info INTEGER NOT NULL DEFAULT 0
                    """
                )
            )


def ensure_user_college_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    ALTER TABLE users
                    ADD COLUMN IF NOT EXISTS college TEXT
                    """
                )
            )
            conn.execute(
                text(
                    """
                    UPDATE users
                    SET college = 'bis_cairo_boys'
                    WHERE college IS NULL OR TRIM(college) = ''
                    """
                )
            )
            return

        cols = conn.execute(text("PRAGMA table_info('users')")).fetchall()
        col_names = {row[1] for row in cols}
        if "college" not in col_names:
            conn.execute(
                text(
                    """
                    ALTER TABLE users
                    ADD COLUMN college TEXT DEFAULT 'bis_cairo_boys'
                    """
                )
            )
        conn.execute(
            text(
                """
                UPDATE users
                SET college = 'bis_cairo_boys'
                WHERE college IS NULL OR TRIM(college) = ''
                """
            )
        )


def ensure_schedule_college_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    ALTER TABLE schedules
                    ADD COLUMN IF NOT EXISTS college TEXT
                    """
                )
            )
            conn.execute(
                text(
                    """
                    UPDATE schedules
                    SET college = 'bis_cairo_boys'
                    WHERE college IS NULL OR TRIM(college) = ''
                    """
                )
            )
            return

        cols = conn.execute(text("PRAGMA table_info('schedules')")).fetchall()
        col_names = {row[1] for row in cols}
        if "college" not in col_names:
            conn.execute(
                text(
                    """
                    ALTER TABLE schedules
                    ADD COLUMN college TEXT DEFAULT 'bis_cairo_boys'
                    """
                )
            )
        conn.execute(
            text(
                """
                UPDATE schedules
                SET college = 'bis_cairo_boys'
                WHERE college IS NULL OR TRIM(college) = ''
                """
            )
        )


def ensure_schedule_group_settings_schema():
    dialect = engine.dialect.name
    with engine.begin() as conn:
        if dialect == "postgresql":
            conn.execute(
                text(
                    """
                    CREATE TABLE IF NOT EXISTS schedule_group_settings (
                        id SERIAL PRIMARY KEY,
                        college TEXT NOT NULL,
                        "group" TEXT NOT NULL,
                        is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
                        UNIQUE (college, "group")
                    )
                    """
                )
            )
            return

        conn.execute(
            text(
                """
                CREATE TABLE IF NOT EXISTS schedule_group_settings (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    college TEXT NOT NULL,
                    "group" TEXT NOT NULL,
                    is_enabled INTEGER NOT NULL DEFAULT 0,
                    UNIQUE (college, "group")
                )
                """
            )
        )


def ensure_performance_indexes():
    # WHY: Endpoints with pagination rely on stable ORDER BY columns.
    # Adding indexes keeps page fetches fast as table sizes grow.
    statements = [
        "CREATE INDEX IF NOT EXISTS idx_users_college ON users (college)",
        "CREATE INDEX IF NOT EXISTS idx_users_phone ON users (phone)",
        "CREATE INDEX IF NOT EXISTS idx_notes_created_at ON notes (created_at)",
        "CREATE INDEX IF NOT EXISTS idx_study_subjects_year_term_name ON study_subjects (year, term, name)",
        "CREATE INDEX IF NOT EXISTS idx_study_files_subject_id ON study_files (subject_id)",
        "CREATE INDEX IF NOT EXISTS idx_note_orders_user_created_at ON note_orders (user_id, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_note_orders_note_id ON note_orders (note_id)",
        "CREATE INDEX IF NOT EXISTS idx_notifications_user_created_at ON notifications (user_id, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_notifications_user_read_created_at ON notifications (user_id, is_read, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_notifications_user_type_status_created_at ON notifications (user_id, type, status, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_note_orders_created_at ON note_orders (created_at)",
        "CREATE INDEX IF NOT EXISTS idx_forum_posts_created_at ON forum_posts (created_at)",
        "CREATE INDEX IF NOT EXISTS idx_forum_posts_sub_created_at ON forum_posts (sub_id, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_forum_posts_user_created_at ON forum_posts (user_id, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_forum_post_votes_user_post ON forum_post_votes (user_id, post_id)",
        "CREATE INDEX IF NOT EXISTS idx_forum_members_user_sub ON forum_members (user_id, sub_id)",
        "CREATE INDEX IF NOT EXISTS idx_forum_members_sub_joined_at ON forum_members (sub_id, joined_at)",
        "CREATE INDEX IF NOT EXISTS idx_forum_comments_post_created_at ON forum_comments (post_id, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_forum_comments_user_id ON forum_comments (user_id)",
        "CREATE INDEX IF NOT EXISTS idx_forum_comments_parent_comment_id ON forum_comments (parent_comment_id)",
        "CREATE INDEX IF NOT EXISTS idx_schedule_group_settings_college_group ON schedule_group_settings (college, \"group\")",
    ]
    with engine.begin() as conn:
        for stmt in statements:
            conn.execute(text(stmt))



# ---------- Uploads ----------
UPLOAD_ROOT = Path("uploads")
AVATAR_DIR = UPLOAD_ROOT / "avatars"
AVATAR_DIR.mkdir(parents=True, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=str(UPLOAD_ROOT)), name="uploads")

from fastapi.middleware.cors import CORSMiddleware

app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:5173",  # React Admin
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def hash_password(password: str) -> str:
    return hashlib.sha256(password.encode("utf-8")).hexdigest()
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def get_current_user(
    authorization: str = Header(None),
    db: Session = Depends(get_db)
):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing token")

    token = authorization.split(" ")[1]

    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        user_id = int(payload.get("sub"))
    except Exception:
        raise HTTPException(status_code=401, detail="Invalid token")

    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        # User referenced by token no longer exists (stale session / DB reset).
        raise HTTPException(status_code=401, detail="Session expired. Please log in again.")

    return user

def require_admin(user: User = Depends(get_current_user)):
    if not user.is_admin and not is_owner_user(user):
        raise HTTPException(status_code=403, detail="Admins only")
    return user


pwd_context = CryptContext(schemes=["pbkdf2_sha256"], deprecated="auto")

# ✅ غيره لحاجة قوية
SECRET_KEY = os.getenv("SECRET_KEY")
ALGORITHM = "HS256"
DEFAULT_OWNER_UNIVERSITY_ID = "20266197"
OWNER_UNIVERSITY_ID = (
    os.getenv("APP_OWNER_UNIVERSITY_ID") or DEFAULT_OWNER_UNIVERSITY_ID
).strip()
_owner_user_id_raw = (os.getenv("APP_OWNER_USER_ID") or "").strip()
OWNER_USER_ID = int(_owner_user_id_raw) if _owner_user_id_raw.isdigit() else None


def is_owner_user(user: User) -> bool:
    if user is None:
        return False
    if OWNER_USER_ID is not None and user.id == OWNER_USER_ID:
        return True
    if OWNER_UNIVERSITY_ID and str(user.university_id).strip() == OWNER_UNIVERSITY_ID:
        return True
    return False


def require_owner(user: User = Depends(get_current_user)):
    if OWNER_USER_ID is None and not OWNER_UNIVERSITY_ID:
        raise HTTPException(status_code=403, detail="Owner is not configured")
    if not is_owner_user(user):
        raise HTTPException(status_code=403, detail="Owner only")
    return user


UNIVERSITY_ID_REGEX = re.compile(r"^[A-Za-z0-9_.\u0600-\u06FF]{3,30}$")
NAME_REGEX = re.compile(r"^[A-Za-z\u0600-\u06FF][A-Za-z\u0600-\u06FF\s'.-]{1,59}$")
EMAIL_REGEX = re.compile(r"^[^\s@]+@[^\s@]+\.[^\s@]+$")
PHONE_REGEX = re.compile(r"^\+?\d{10,15}$")
SEAT_NUMBER_REGEX = re.compile(r"^[A-Za-z0-9\-_\/]{1,20}$")
SCHEDULE_DAYS = {"sat", "sun", "mon", "tue", "wed", "thu", "fri"}
SCHEDULE_GROUPS = {"A", "B", "C", "D"}
SCHEDULE_GROUP_ORDER = ["A", "B", "C", "D"]
SCHEDULE_TYPES = {"lecture", "lab", "workshop"}
COLLEGE_OPTIONS = {
    "bis_cairo_boys": "bis القاهرة بنين",
    "bis_cairo_girls": "bis القاهرة بنات",
    "bis_assiut_girls": "bis اسيوط بنات",
    "bis_tafahna_girls": "bis تفهنا بنات",
}
DEFAULT_COLLEGE = "bis_cairo_boys"


def _clean_optional(value: Optional[str]) -> Optional[str]:
    if value is None:
        return None
    cleaned = value.strip()
    return cleaned or None


def normalize_university_id(value: str) -> str:
    cleaned = (value or "").strip()
    if not UNIVERSITY_ID_REGEX.match(cleaned):
        raise HTTPException(
            status_code=400,
            detail="Username must be 3-30 characters and can include letters, numbers, _ and .",
        )
    return cleaned


def _username_seed_from_name(value: str) -> str:
    cleaned = (value or "").strip().lower()
    cleaned = re.sub(r"\s+", "_", cleaned)
    cleaned = re.sub(r"[^A-Za-z0-9_.\u0600-\u06FF]", "", cleaned)
    cleaned = re.sub(r"_+", "_", cleaned)
    cleaned = cleaned.strip("_.")
    if not cleaned:
        cleaned = "user"
    if len(cleaned) > 30:
        cleaned = cleaned[:30].rstrip("_.")
    if len(cleaned) < 3:
        cleaned = f"{cleaned}123"[:30]
    return cleaned


def _username_with_suffix(seed: str, suffix: int) -> Optional[str]:
    if suffix <= 0:
        return seed
    suffix_text = f"_{suffix}"
    max_seed_len = 30 - len(suffix_text)
    if max_seed_len < 3:
        return None
    trimmed_seed = seed[:max_seed_len].rstrip("_.")
    if len(trimmed_seed) < 3:
        return None
    return f"{trimmed_seed}{suffix_text}"


def suggest_usernames_from_name(name: str, db: Session, *, limit: int = 5) -> list[str]:
    seed = _username_seed_from_name(name)
    suggestions: list[str] = []
    suffix = 0
    attempts = 0
    while len(suggestions) < limit and attempts < 200:
        candidate = _username_with_suffix(seed, suffix)
        suffix += 1
        attempts += 1
        if candidate is None or candidate in suggestions:
            continue
        if not UNIVERSITY_ID_REGEX.match(candidate):
            continue
        exists = db.query(User.id).filter(User.university_id == candidate).first()
        if exists:
            continue
        suggestions.append(candidate)
    return suggestions


def normalize_required_text(
    value: str,
    *,
    field_name: str,
    min_length: int = 1,
    max_length: int = 255,
) -> str:
    cleaned = (value or "").strip()
    if not cleaned:
        raise HTTPException(status_code=400, detail=f"{field_name} is required")
    if len(cleaned) < min_length:
        raise HTTPException(
            status_code=400,
            detail=f"{field_name} must be at least {min_length} characters",
        )
    if len(cleaned) > max_length:
        raise HTTPException(
            status_code=400,
            detail=f"{field_name} is too long (max {max_length})",
        )
    return cleaned


def normalize_full_name(value: str, *, required: bool = True) -> Optional[str]:
    cleaned = (value or "").strip()
    if not cleaned:
        if required:
            raise HTTPException(status_code=400, detail="Name is required")
        return None
    if len(cleaned) < 2:
        raise HTTPException(status_code=400, detail="Name is too short")
    if len(cleaned) > 60:
        raise HTTPException(status_code=400, detail="Name is too long")
    if not NAME_REGEX.match(cleaned):
        raise HTTPException(
            status_code=400,
            detail="Name must contain letters only",
        )
    return cleaned


def normalize_password(value: str) -> str:
    raw = value or ""
    if not raw.strip():
        raise HTTPException(status_code=400, detail="Password is required")
    if len(raw) < 6:
        raise HTTPException(status_code=400, detail="Password must be at least 6 characters")
    if len(raw) > 128:
        raise HTTPException(status_code=400, detail="Password is too long")
    return raw


def normalize_email_optional(value: Optional[str]) -> Optional[str]:
    cleaned = _clean_optional(value)
    if cleaned is None:
        return None
    if not EMAIL_REGEX.match(cleaned):
        raise HTTPException(status_code=400, detail="Invalid email format")
    return cleaned


def normalize_phone_optional(value: Optional[str], *, required: bool = False) -> Optional[str]:
    cleaned = _clean_optional(value)
    if cleaned is None:
        if required:
            raise HTTPException(status_code=400, detail="Phone is required")
        return None
    normalized = re.sub(r"[^\d+]", "", cleaned)
    if not PHONE_REGEX.match(normalized):
        raise HTTPException(status_code=400, detail="Invalid phone number")
    return normalized


def normalize_seat_number(value: str) -> str:
    cleaned = (value or "").strip()
    if not SEAT_NUMBER_REGEX.match(cleaned):
        raise HTTPException(status_code=400, detail="Invalid seat number")
    return cleaned


def normalize_text_optional(value: Optional[str], *, max_length: int = 500) -> Optional[str]:
    cleaned = _clean_optional(value)
    if cleaned is None:
        return None
    if len(cleaned) > max_length:
        raise HTTPException(
            status_code=400,
            detail=f"Text is too long (max {max_length})",
        )
    return cleaned


def normalize_social_link_optional(
    value: Optional[str],
    *,
    field_name: str,
    allow_username: bool = False,
    allow_phone: bool = False,
) -> Optional[str]:
    cleaned = _clean_optional(value)
    if cleaned is None:
        return None

    if allow_username and cleaned.startswith("@") and len(cleaned) >= 2:
        return cleaned

    if allow_phone:
        digits = re.sub(r"[^\d]", "", cleaned)
        if 10 <= len(digits) <= 15:
            return cleaned

    with_scheme = cleaned if cleaned.startswith(("http://", "https://")) else f"https://{cleaned}"
    parsed = urlparse(with_scheme)
    host = (parsed.netloc or "").strip()
    if not host or "." not in host:
        raise HTTPException(status_code=400, detail=f"Invalid {field_name} link")
    return cleaned


def normalize_optional_url(value: Optional[str], *, field_name: str = "URL") -> Optional[str]:
    cleaned = _clean_optional(value)
    if cleaned is None:
        return None

    # Allow using a hostname without scheme.
    with_scheme = cleaned if cleaned.startswith(("http://", "https://")) else f"https://{cleaned}"
    parsed = urlparse(with_scheme)
    host = (parsed.netloc or "").strip()
    if not host:
        raise HTTPException(status_code=400, detail=f"Invalid {field_name}")
    return with_scheme


def normalize_college(value: Optional[str], *, required: bool = True) -> str:
    cleaned = (value or "").strip().lower()
    if not cleaned:
        if required:
            raise HTTPException(status_code=400, detail="College is required")
        return DEFAULT_COLLEGE
    if cleaned not in COLLEGE_OPTIONS:
        if not required:
            return DEFAULT_COLLEGE
        allowed = ", ".join(sorted(COLLEGE_OPTIONS.keys()))
        raise HTTPException(
            status_code=400,
            detail=f"Invalid college. Allowed values: {allowed}",
        )
    return cleaned


def normalize_schedule_day(value: str) -> str:
    cleaned = (value or "").strip().lower()
    if cleaned not in SCHEDULE_DAYS:
        raise HTTPException(status_code=400, detail="Invalid day")
    return cleaned


def normalize_schedule_group(value: str) -> str:
    cleaned = (value or "").strip().upper()
    if cleaned not in SCHEDULE_GROUPS:
        raise HTTPException(status_code=400, detail="Invalid group")
    return cleaned


def _normalize_db_bool(value) -> bool:
    if isinstance(value, bool):
        return value
    if isinstance(value, (int, float)):
        return value != 0
    if isinstance(value, str):
        cleaned = value.strip().lower()
        return cleaned in {"1", "true", "t", "yes", "y", "on"}
    return False


def _set_schedule_group_enabled(
    db: Session,
    *,
    college: str,
    group: str,
    is_enabled: bool,
) -> None:
    update_result = db.execute(
        text(
            """
            UPDATE schedule_group_settings
            SET is_enabled = :is_enabled
            WHERE college = :college AND "group" = :group
            """
        ),
        {
            "college": college,
            "group": group,
            "is_enabled": is_enabled,
        },
    )
    if int(update_result.rowcount or 0) > 0:
        return

    db.execute(
        text(
            """
            INSERT INTO schedule_group_settings (college, "group", is_enabled)
            VALUES (:college, :group, :is_enabled)
            """
        ),
        {
            "college": college,
            "group": group,
            "is_enabled": is_enabled,
        },
    )


def _seed_schedule_groups_for_college(db: Session, college: str) -> None:
    existing = db.execute(
        text(
            """
            SELECT COUNT(*) AS count_rows
            FROM schedule_group_settings
            WHERE college = :college
            """
        ),
        {"college": college},
    ).mappings().first()
    if existing and int(existing.get("count_rows") or 0) > 0:
        return

    for group in SCHEDULE_GROUP_ORDER:
        _set_schedule_group_enabled(
            db,
            college=college,
            group=group,
            is_enabled=(group == "A"),
        )
    db.commit()


def get_enabled_schedule_groups(db: Session, college: str) -> list[str]:
    _seed_schedule_groups_for_college(db=db, college=college)
    rows = db.execute(
        text(
            """
            SELECT "group", is_enabled
            FROM schedule_group_settings
            WHERE college = :college
            """
        ),
        {"college": college},
    ).mappings().all()
    enabled_map = {
        str(row["group"]).upper(): _normalize_db_bool(row["is_enabled"])
        for row in rows
    }
    enabled = [group for group in SCHEDULE_GROUP_ORDER if enabled_map.get(group, False)]
    if not enabled:
        enabled = ["A"]
    return enabled


def is_sub_admin_user(db: Session, user_id: int, sub_id: int) -> bool:
    member = db.query(ForumMember).filter(
        ForumMember.sub_id == sub_id,
        ForumMember.user_id == user_id,
        ForumMember.is_sub_admin == True,
    ).first()
    return member is not None


def can_moderate_sub(db: Session, user: User, sub_id: int) -> bool:
    if is_owner_user(user) or bool(user.is_admin):
        return True
    return is_sub_admin_user(db=db, user_id=user.id, sub_id=sub_id)


def serialize_public_profile(u: User, *, include_private: bool = False) -> dict:
    college = normalize_college(getattr(u, "college", None), required=False)
    hide_private_info = bool(getattr(u, "hide_private_info", False))
    hide_private = hide_private_info and not include_private

    payload = {
        "id": u.id,
        "full_name": u.name,
        "avatar": u.avatar,
        "bio": u.bio,
        "is_owner": is_owner_user(u),
        "is_admin": bool(u.is_admin),
        "hide_private_info": hide_private_info,
        "study_year": u.study_year,
        "study_group": u.study_group,
    }

    if not hide_private:
        payload.update({
            "university_id": u.university_id,
            "college": college,
            "college_label": COLLEGE_OPTIONS.get(college, COLLEGE_OPTIONS[DEFAULT_COLLEGE]),
            "email": u.email,
            "phone": u.phone,
            "seat_number": u.university_id,
            "whatsapp_link": u.whatsapp_link,
            "facebook_link": u.facebook_link,
            "instagram_link": u.instagram_link,
            "linkedin_link": u.linkedin_link,
            "x_link": u.x_link,
        })
    else:
        payload.update({
            "university_id": None,
            "college": None,
            "college_label": None,
            "email": None,
            "phone": None,
            "seat_number": None,
            "whatsapp_link": None,
            "facebook_link": None,
            "instagram_link": None,
            "linkedin_link": None,
            "x_link": None,
        })

    return payload


DEFAULT_PAGE_SIZE = 20
MAX_PAGE_SIZE = 50
LEGACY_BATCH_SIZE = 50


def _paginated_payload(items: list, *, page: int, page_size: int, total_count: int) -> dict:
    return {
        "items": items,
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }


def _serialize_admin_user(u: User) -> dict:
    college = normalize_college(getattr(u, "college", None), required=False)
    return {
        "id": u.id,
        "university_id": u.university_id,
        "college": college,
        "college_label": COLLEGE_OPTIONS.get(
            college,
            COLLEGE_OPTIONS[DEFAULT_COLLEGE],
        ),
        "name": u.name,
        "avatar": u.avatar,
        "email": u.email,
        "phone": u.phone,
        "study_year": u.study_year,
        "study_group": u.study_group,
        "is_admin": u.is_admin,
        "is_owner": is_owner_user(u),
    }


def _iter_query(query, *, batch_size: int = LEGACY_BATCH_SIZE):
    return query.yield_per(batch_size)


def _stream_file_chunks(file_obj, *, chunk_size: int = 64 * 1024):
    try:
        while True:
            chunk = file_obj.read(chunk_size)
            if not chunk:
                break
            yield chunk
    finally:
        file_obj.close()


# ---------- DB ----------
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


# ---------- Auth helpers ----------
def create_token(user_id: int):
    payload = {"sub": str(user_id), "iat": int(time.time())}
    return jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)


def decode_token(token: str) -> Optional[int]:
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return int(payload.get("sub"))
    except Exception:
        return None


class HealthResponse(BaseModel):
    status: str


@app.get("/")
def root():
    return {
        "status": "ok",
        "service": "Al-Azhar BIS API",
        "health": "/health",
    }


@app.post("/")
def root_post():
    # Some platform probes or misconfigured clients may POST to root.
    # Return a stable response instead of noisy 404 logs.
    return {
        "status": "ok",
        "message": "API root is reachable. Use specific endpoints.",
    }


@app.get("/health", response_model=HealthResponse)
async def health():
    return {"status": "ok"}

# ===================== SCHEDULE =====================
from sqlalchemy import text
from supabase import create_client
import os, time

SUPABASE_URL = (os.getenv("SUPABASE_URL") or "").strip().strip("'\"")
SUPABASE_SERVICE_KEY = (os.getenv("SUPABASE_SERVICE_KEY") or "").strip().strip("'\"")

if not SUPABASE_URL or not SUPABASE_SERVICE_KEY:
    print("WARNING: SUPABASE_URL or SUPABASE_SERVICE_KEY is missing from environment")

supabase = create_client(SUPABASE_URL, SUPABASE_SERVICE_KEY)

print("=== SUPABASE CONFIG DIAG ===", flush=True)
print("SUPABASE_URL =", SUPABASE_URL, flush=True)
print("SERVICE KEY EXISTS =", bool(SUPABASE_SERVICE_KEY), flush=True)
print("SERVICE KEY LENGTH =", len(SUPABASE_SERVICE_KEY), flush=True)
print("SERVICE KEY PREFIX =", SUPABASE_SERVICE_KEY[:20] + "...", flush=True)
print("=== END SUPABASE CONFIG DIAG ===", flush=True)


@app.post("/me/avatar")
def upload_avatar(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    allowed_ext = {".jpg", ".jpeg", ".png", ".webp", ".gif"}
    ext = os.path.splitext(file.filename or "")[1].lower()
    content_type = (file.content_type or "").lower()

    # Some clients send octet-stream or no extension for valid images.
    # Default to jpg instead of rejecting with 400.
    if ext not in allowed_ext:
        ext = ".jpg"

    filename = f"user_{user.id}{ext}"

    safe_content_type = content_type if content_type.startswith("image/") else "image/jpeg"
    if safe_content_type == "image/jpeg" and ext == ".png":
        safe_content_type = "image/png"
    elif safe_content_type == "image/jpeg" and ext == ".webp":
        safe_content_type = "image/webp"
    elif safe_content_type == "image/jpeg" and ext == ".gif":
        safe_content_type = "image/gif"

    data = file.file.read()

    try:
        print(f"DEBUG: Attempting to upload {filename} to Supabase bucket 'avatars'. Size: {len(data)} bytes, Content-Type: {safe_content_type}")
        # Use string "true" for upsert as required by supabase-py headers
        res = supabase.storage.from_("avatars").upload(
            filename,
            data,
            {"content-type": safe_content_type, "upsert": "true"},
        )
        print(f"DEBUG: Supabase upload response: {res}")
    except Exception as e:
        print(f"AVATAR UPLOAD ERROR during Supabase upload: {type(e).__name__}: {e}")
        raise HTTPException(status_code=500, detail=str(e))

    try:
        public_url = supabase.storage.from_("avatars").get_public_url(filename)
        print(f"DEBUG: Supabase get_public_url response type: {type(public_url)}, value: {public_url}")

        if isinstance(public_url, dict):
            public_url = public_url.get("publicURL") or public_url.get("publicUrl")
    except Exception as e:
        print(f"AVATAR UPLOAD ERROR during URL generation: {type(e).__name__}: {e}")
        raise HTTPException(status_code=500, detail=f"URL generation failed: {e}")

    if not public_url:
        print(f"AVATAR UPLOAD ERROR: No public URL returned from Supabase for {filename}")
        raise HTTPException(status_code=500, detail="No public URL returned")

    try:
        u = db.query(User).filter(User.id == user.id).first()
        if not u:
            print(f"AVATAR UPLOAD ERROR: User {user.id} not found in database")
            raise HTTPException(status_code=404, detail="User not found")

        u.avatar = public_url
        db.commit()
        db.refresh(u)
        print(f"DEBUG: User {user.id} avatar updated successfully to: {public_url}")
    except Exception as e:
        print(f"AVATAR UPLOAD ERROR during database update: {type(e).__name__}: {e}")
        db.rollback()
        raise HTTPException(status_code=500, detail=f"Database update failed: {e}")

    return {"avatar": public_url}






@app.get("/schedule")
def get_schedule(
    day: str = Query(..., description="sat/sun/mon/tue/wed/thu/fri"),
    group: str = Query(..., description="A/B/C/D"),
    college: Optional[str] = Query(
        None,
        description="bis_cairo_boys/bis_cairo_girls/bis_assiut_girls/bis_tafahna_girls",
    ),
    study_year: Optional[int] = Query(None, ge=1, le=4, description="1-4"),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    day = normalize_schedule_day(day)
    group = normalize_schedule_group(group)
    viewer_college = normalize_college(getattr(user, "college", None), required=False)
    if is_owner_user(user) or bool(user.is_admin):
        college_key = normalize_college(college, required=False) if college else viewer_college
    else:
        college_key = viewer_college
    enabled_groups = get_enabled_schedule_groups(db=db, college=college_key)
    if group not in enabled_groups:
        raise HTTPException(
            status_code=400,
            detail=f"Group {group} is not enabled for this college",
        )

    # Use study_year from user profile if not explicitly provided
    if study_year is None:
        study_year = getattr(user, "study_year", None) or 1

    base_params: dict = {"day": day, "group": group, "college": college_key, "study_year": study_year}

    items = db.execute(
        text(
            """
            SELECT id, day, "group", college, study_year, subject, subject_code, start_time, end_time, place, type
            FROM schedules
            WHERE LOWER(TRIM(day)) = :day
              AND UPPER(TRIM(COALESCE(NULLIF("group", ''), 'A'))) = :group
              AND LOWER(COALESCE(NULLIF(TRIM(college), ''), :college)) = :college
              AND COALESCE(NULLIF(study_year, 0), :study_year) = :study_year
            ORDER BY start_time
            """
        ),
        base_params,
    ).mappings().all()

    # Admin-only fallback for legacy rows where `college` is stored as a label
    # or other non-normalized value. Keeps student queries strict.
    if (
        not items
        and (is_owner_user(user) or bool(user.is_admin))
        and college is not None
        and str(college).strip() != ""
    ):
        items = db.execute(
            text(
                """
                SELECT id, day, "group", college, study_year, subject, subject_code, start_time, end_time, place, type
                FROM schedules
                WHERE LOWER(TRIM(day)) = :day
                  AND UPPER(TRIM(COALESCE(NULLIF("group", ''), 'A'))) = :group
                  AND COALESCE(NULLIF(study_year, 0), :study_year) = :study_year
                ORDER BY start_time
                """
            ),
            {"day": day, "group": group, "study_year": study_year},
        ).mappings().all()
    return {"items": [dict(row) for row in items]}


@app.get("/schedule/groups")
def get_schedule_groups(
    college: Optional[str] = Query(
        None,
        description="bis_cairo_boys/bis_cairo_girls/bis_assiut_girls/bis_tafahna_girls",
    ),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    viewer_college = normalize_college(getattr(user, "college", None), required=False)
    if is_owner_user(user) or bool(user.is_admin):
        college_key = normalize_college(college, required=False) if college else viewer_college
    else:
        college_key = viewer_college

    enabled = get_enabled_schedule_groups(db=db, college=college_key)
    return {
        "college": college_key,
        "college_label": COLLEGE_OPTIONS.get(college_key, COLLEGE_OPTIONS[DEFAULT_COLLEGE]),
        "groups": enabled,
        "all_groups": SCHEDULE_GROUP_ORDER,
    }


@app.post("/schedule")
def add_schedule_item(
    payload: dict = Body(...),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    day = normalize_schedule_day(str(payload.get("day") or ""))
    group = normalize_schedule_group(str(payload.get("group") or ""))
    subject = normalize_required_text(
        str(payload.get("subject") or ""),
        field_name="Subject",
        min_length=1,
        max_length=255,
    )
    start_time = normalize_required_text(
        str(payload.get("start_time") or ""),
        field_name="Start time",
        min_length=1,
        max_length=20,
    )
    end_time = normalize_required_text(
        str(payload.get("end_time") or ""),
        field_name="End time",
        min_length=1,
        max_length=20,
    )
    place = normalize_required_text(
        str(payload.get("place") or ""),
        field_name="Place",
        min_length=1,
        max_length=255,
    )
    item_type = (str(payload.get("type") or "lecture")).strip().lower()
    if item_type not in SCHEDULE_TYPES:
        raise HTTPException(status_code=400, detail="Invalid schedule type")
    college = normalize_college(
        str(payload.get("college") or getattr(admin, "college", DEFAULT_COLLEGE))
    )
    enabled_groups = get_enabled_schedule_groups(db=db, college=college)
    if group not in enabled_groups:
        raise HTTPException(
            status_code=400,
            detail=f"Group {group} is not enabled for this college",
        )
    raw_subject_code = payload.get("subject_code")
    subject_code = normalize_text_optional(
        str(raw_subject_code) if raw_subject_code is not None else None,
        max_length=255,
    )
    owner_university_id = (str(getattr(admin, "university_id", "")).strip() or "system")

    # 🆕 Study year from payload (default to 1)
    study_year = int(payload.get("study_year") or 1)
    study_year = max(1, min(4, study_year))

    db.execute(
        text(
            """
            INSERT INTO schedules
              (university_id, day, "group", college, study_year, subject, subject_code, start_time, end_time, place, type)
            VALUES
              (:uid, :day, :group, :college, :study_year, :subject, :code, :start, :end, :place, :type)
            """
        ),
        {
            "uid": owner_university_id,
            "day": day,
            "group": group,
            "college": college,
            "study_year": study_year,
            "subject": subject,
            "code": subject_code,
            "start": start_time,
            "end": end_time,
            "place": place,
            "type": item_type,
        },
    )
    db.commit()
    return {"message": "schedule item added"}


@app.get("/admin/schedule/groups")
def admin_get_schedule_groups(
    college: str = Query(
        ...,
        description="bis_cairo_boys/bis_cairo_girls/bis_assiut_girls/bis_tafahna_girls",
    ),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    college_key = normalize_college(college)
    enabled = get_enabled_schedule_groups(db=db, college=college_key)
    return {
        "college": college_key,
        "college_label": COLLEGE_OPTIONS.get(college_key, COLLEGE_OPTIONS[DEFAULT_COLLEGE]),
        "groups": enabled,
        "all_groups": SCHEDULE_GROUP_ORDER,
    }


@app.post("/admin/schedule/groups")
def admin_set_schedule_groups(
    payload: dict = Body(...),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    college_key = normalize_college(str(payload.get("college") or ""))
    raw_enabled = payload.get("enabled_groups")
    if not isinstance(raw_enabled, list):
        raise HTTPException(status_code=400, detail="enabled_groups must be a list")

    enabled_groups = []
    for value in raw_enabled:
        enabled_groups.append(normalize_schedule_group(str(value)))
    enabled_groups = list(dict.fromkeys(enabled_groups))
    if not enabled_groups:
        raise HTTPException(status_code=400, detail="At least one group must be enabled")

    enabled_set = set(enabled_groups)
    for group in SCHEDULE_GROUP_ORDER:
        _set_schedule_group_enabled(
            db,
            college=college_key,
            group=group,
            is_enabled=(group in enabled_set),
        )
    db.commit()

    return {
        "message": "Schedule groups updated",
        "college": college_key,
        "college_label": COLLEGE_OPTIONS.get(college_key, COLLEGE_OPTIONS[DEFAULT_COLLEGE]),
        "groups": [g for g in SCHEDULE_GROUP_ORDER if g in enabled_set],
        "all_groups": SCHEDULE_GROUP_ORDER,
    }


@app.get("/admin/schedule/stats")
def admin_schedule_stats(
    limit: int = Query(200, ge=1, le=1000),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    total = db.execute(text("SELECT COUNT(*) AS c FROM schedules")).mappings().first()
    total_count = int((total or {}).get("c") or 0)

    rows = db.execute(
        text(
            """
            SELECT
              COALESCE(NULLIF(TRIM(day), ''), '(null)') AS day,
              COALESCE(NULLIF(TRIM("group"), ''), '(null)') AS "group",
              COALESCE(NULLIF(TRIM(college), ''), '(null)') AS college,
              COUNT(*) AS count
            FROM schedules
            GROUP BY 1, 2, 3
            ORDER BY count DESC
            LIMIT :limit
            """
        ),
        {"limit": limit},
    ).mappings().all()

    return {
        "total": total_count,
        "top": [dict(r) for r in rows],
    }

    
@app.post("/admin/users/remove-admin")
def remove_admin(
    target_user_id: Optional[int] = None,
    target_university_id: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_owner),
):
    if target_user_id is None and (target_university_id is None or not target_university_id.strip()):
        raise HTTPException(
            status_code=400,
            detail="Provide target_user_id or target_university_id",
        )

    if target_user_id is not None:
        user = db.query(User).filter(User.id == target_user_id).first()
    else:
        user = db.query(User).filter(
            User.university_id == target_university_id.strip()
        ).first()

    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    if current_user.id == user.id:
        raise HTTPException(status_code=400, detail="You cannot remove your own admin role")

    user.is_admin = False
    db.commit()
    db.refresh(user)

    return {
        "message": "Admin role removed",
        "user": {
            "id": user.id,
            "university_id": user.university_id,
            "is_admin": user.is_admin,
        },
    }





# ---------- Schemas ----------
# ====== schema ======
from pydantic import BaseModel, EmailStr
from typing import Optional

class UpdateProfileRequest(BaseModel):
    name: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[EmailStr] = None
    avatar: Optional[str] = None

    
class SubjectCreateRequest(BaseModel):
    year: int = Field(..., ge=1, le=4)
    term: int = Field(..., ge=1, le=2)
    name: str


class FileCreateRequest(BaseModel):
    subject_id: int
    title: str
    drive_url: str


class NoteCreateRequest(BaseModel):
    subject_name: str
    doctor_name: str
    price: float
    status: str = Field("available", pattern="^(available|sold_out)$")

from typing import Optional

class RegisterRequest(BaseModel):
    university_id: str = Field(..., min_length=3)
    college: str = Field(..., min_length=2)
    name: str = Field(..., min_length=2)
    avatar: str = Field("male", pattern="^(male|female)$")
    password: str = Field(..., min_length=6)
    email: Optional[str] = None
    phone: Optional[str] = None
    hide_private_info: Optional[bool] = None
    # 🆕 Study year & group
    study_year: int = Field(default=1, ge=1, le=4)
    study_group: str = Field(default="A", pattern=r"^[A-D]$")


class LoginRequest(BaseModel):
    university_id: str
    password: str


class GoogleAuthRequest(BaseModel):
    id_token: str


class GoogleRegisterRequest(BaseModel):
    id_token: str
    university_id: str
    college: str
    name: str
    avatar: str = "male"
    phone: Optional[str] = None
    hide_private_info: Optional[bool] = None
    # 🆕 Study year & group
    study_year: int = Field(default=1, ge=1, le=4)
    study_group: str = Field(default="A", pattern=r"^[A-D]$")


class SubjectCreateRequest(BaseModel):
    year: int = Field(..., ge=1, le=4)
    term: int = Field(..., ge=1, le=2)
    name: str


class FileCreateRequest(BaseModel):
    subject_id: int
    title: str
    drive_url: str


class NoteCreateRequest(BaseModel):
    subject_name: str
    doctor_name: str
    price: float
    status: str = Field("available", pattern="^(available|sold_out)$")


class OrderRequest(BaseModel):
    note_id: int
    full_name: str
    phone: str
    seat_number: str


class SubCreateRequest(BaseModel):
    subject_name: str


class PostCreateRequest(BaseModel):
    sub_id: int
    title: str
    body: str


class CommentCreateRequest(BaseModel):
    post_id: int
    body: str
    parent_comment_id: Optional[int] = None



class NotificationCreateRequest(BaseModel):
    user_id: int
    title: str
    message: str


class PopupMessageCreateRequest(BaseModel):
    user_id: int
    message: str
    expires_at: Optional[datetime] = None
    link_url: Optional[str] = None
    link_label: Optional[str] = None


class PublicProfileUpdateRequest(BaseModel):
    full_name: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    avatar: Optional[str] = None
    bio: Optional[str] = None
    whatsapp_link: Optional[str] = None
    facebook_link: Optional[str] = None
    instagram_link: Optional[str] = None
    linkedin_link: Optional[str] = None
    x_link: Optional[str] = None
    hide_private_info: Optional[bool] = None
    study_year: Optional[int] = Field(default=None, ge=1, le=4)
    study_group: Optional[str] = Field(default=None, pattern=r"^[A-D]$")


# ---------- Health ----------
@app.get("/hello")
def hello():
    return {"message": "Hello from Al-Azhar BIS API 🚀"}


# ---------- Auth ----------
# ====== endpoint ======
@app.patch("/me")
def update_me(
    req: UpdateProfileRequest,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    u = db.query(User).filter(User.id == user.id).first()
    if not u:
        raise HTTPException(status_code=404, detail="User not found")

    updated = False

    if req.name is not None:
        u.name = normalize_full_name(req.name)
        updated = True

    if req.phone is not None:
        u.phone = normalize_phone_optional(req.phone)
        updated = True

    if req.email is not None:
        u.email = normalize_email_optional(req.email)
        updated = True

    if req.avatar is not None:
        u.avatar = normalize_text_optional(req.avatar, max_length=2048)
        updated = True

    if not updated:
        return {"message": "nothing to update"}

    db.commit()
    db.refresh(u)

    return {
        "message": "updated",
        "user": {
            "id": u.id,
            "university_id": u.university_id,
            "name": u.name,
            "phone": u.phone,
            "email": u.email,
            "avatar": u.avatar,
        }
    }

@app.post("/auth/register")
def register(req: RegisterRequest, db: Session = Depends(get_db)):
    university_id = normalize_university_id(req.university_id)
    college = normalize_college(req.college)
    full_name = normalize_full_name(req.name)
    password = normalize_password(req.password)
    email = normalize_email_optional(req.email)
    phone = normalize_phone_optional(req.phone)
    hide_private_info = bool(req.hide_private_info)
    existing = db.query(User).filter(User.university_id == university_id).first()
    if existing:
        raise HTTPException(
            status_code=400,
            detail={
                "message": "Username already exists",
                "suggested_usernames": suggest_usernames_from_name(full_name, db),
            },
        )

    hashed = pwd_context.hash(password)

    user = User(
        university_id=university_id,
        college=college,
        name=full_name,
        avatar=req.avatar,
        hashed_password=hashed,
        is_admin=False,
        email=email,
        phone=phone,
        hide_private_info=hide_private_info,
        study_year=req.study_year,
        study_group=req.study_group.upper(),
    )

    db.add(user)
    db.commit()
    return {"message": "User created ✅"}


@app.post("/auth/check-google-user")
async def check_google_user(req: GoogleAuthRequest, db: Session = Depends(get_db)):
    """
    Checks if a user with the email in the Firebase ID Token exists.
    If exists, returns a session token.
    """
    try:
        # Verify Firebase Token
        # NOTE: For production, use firebase-admin or cache Google public keys.
        # This is a simplified verification using jose.
        with urllib.request.urlopen("https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com") as response:
            keys = json.loads(response.read())

        header = jwt.get_unverified_header(req.id_token)
        kid = header.get("kid")
        public_key = keys.get(kid)

        if not public_key:
            raise HTTPException(status_code=401, detail="Invalid token header")

        # FIREBASE_PROJECT_ID = "bis-hub-e7515"
        payload = jwt.decode(
            req.id_token,
            public_key,
            algorithms=["RS256"],
            audience="bis-hub-e7515",
            issuer="https://securetoken.google.com/bis-hub-e7515"
        )

        email = payload.get("email")
        if not email:
            raise HTTPException(status_code=400, detail="Email not found in token")

        user = db.query(User).filter(User.email == email).first()

        if user:
            token = create_token(user.id)
            user_college = normalize_college(getattr(user, "college", None), required=False)
            return {
                "exists": True,
                "access_token": token,
                "user": {
                    "id": user.id,
                    "university_id": user.university_id,
                    "college": user_college,
                    "college_label": COLLEGE_OPTIONS.get(
                        user_college,
                        COLLEGE_OPTIONS[DEFAULT_COLLEGE],
                    ),
                    "name": user.name,
                    "avatar": user.avatar,
                    "is_admin": user.is_admin,
                    "is_owner": is_owner_user(user),
                    "study_year": user.study_year,
                    "study_group": user.study_group,
                }
            }
        else:
            return {"exists": False, "email": email, "name": payload.get("name", "")}

    except Exception as e:
        if isinstance(e, HTTPException):
            raise
        raise HTTPException(status_code=401, detail=f"Token verification failed: {str(e)}")


@app.post("/auth/register-google")
async def register_google(req: GoogleRegisterRequest, db: Session = Depends(get_db)):
    try:
        # Verify Token again to be safe
        with urllib.request.urlopen("https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com") as response:
            keys = json.loads(response.read())

        header = jwt.get_unverified_header(req.id_token)
        kid = header.get("kid")
        public_key = keys.get(kid)

        payload = jwt.decode(
            req.id_token,
            public_key,
            algorithms=["RS256"],
            audience="bis-hub-e7515",
            issuer="https://securetoken.google.com/bis-hub-e7515"
        )

        email = payload.get("email")
        if not email:
            raise HTTPException(status_code=400, detail="Email not found in token")

        # Check if university_id or email already exists
        university_id = normalize_university_id(req.university_id)
        if db.query(User).filter(User.university_id == university_id).first():
            raise HTTPException(status_code=400, detail="Username already exists")

        if db.query(User).filter(User.email == email).first():
            raise HTTPException(status_code=400, detail="Email already registered")

        user = User(
            university_id=university_id,
            college=normalize_college(req.college),
            name=normalize_full_name(req.name),
            avatar=req.avatar,
            email=email,
            phone=normalize_phone_optional(req.phone),
            hide_private_info=bool(req.hide_private_info),
            hashed_password="GOOGLE_AUTH", # Placeholder
            is_admin=False,
            study_year=req.study_year,
            study_group=req.study_group.upper(),
        )

        db.add(user)
        db.commit()
        db.refresh(user)

        token = create_token(user.id)
        return {
            "access_token": token,
            "user": {
                "id": user.id,
                "university_id": user.university_id,
                "name": user.name,
                "avatar": user.avatar,
            }
        }
    except Exception as e:
        if isinstance(e, HTTPException):
            raise
        raise HTTPException(status_code=400, detail=str(e))


from fastapi.concurrency import run_in_threadpool

@app.post("/auth/login")
async def login(req: LoginRequest, db: Session = Depends(get_db)):
    university_id = normalize_university_id(req.university_id)
    password = (req.password or "")

    if not password.strip():
        raise HTTPException(status_code=400, detail="Password is required")

    user = db.query(User).filter(
        User.university_id == university_id
    ).first()

    if not user:
        raise HTTPException(status_code=401, detail="Invalid credentials")

    # ✅ hashing خارج الـ event loop
    valid = await run_in_threadpool(
        pwd_context.verify,
        password,
        user.hashed_password
    )

    if not valid:
        raise HTTPException(status_code=401, detail="Invalid credentials")

    token = create_token(user.id)
    user_college = normalize_college(getattr(user, "college", None), required=False)

    resp = JSONResponse(content={
        "access_token": token,
        "user": {
            "id": user.id,
            "university_id": user.university_id,
            "college": user_college,
            "college_label": COLLEGE_OPTIONS.get(
                user_college,
                COLLEGE_OPTIONS[DEFAULT_COLLEGE],
            ),
            "study_year": user.study_year,
            "study_group": user.study_group,
            "name": user.name,
            "avatar": user.avatar,
            "is_admin": user.is_admin,
            "is_owner": is_owner_user(user),
        }
    })

    resp.set_cookie(
        key="access_token",
        value=token,
        httponly=True,
        samesite="lax",
    )

    return resp



@app.get("/auth/me")
def me(user: User = Depends(get_current_user)):
    college = normalize_college(getattr(user, "college", None), required=False)
    return {
        "id": user.id,
        "university_id": user.university_id,
        "college": college,
        "college_label": COLLEGE_OPTIONS.get(college, COLLEGE_OPTIONS[DEFAULT_COLLEGE]),
        "name": user.name,
        "avatar": user.avatar,
        "study_year": user.study_year,
        "study_group": user.study_group,
        "is_admin": user.is_admin,
        "is_owner": is_owner_user(user),
    }


@app.delete("/auth/me")
def delete_my_account(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    u = db.query(User).filter(User.id == user.id).first()
    if not u:
        raise HTTPException(status_code=404, detail="User not found")
    if u.is_admin or is_owner_user(u):
        raise HTTPException(status_code=403, detail="Admins cannot delete their account")

    uid = u.id

    # Remove forum memberships, votes and comments authored by the user
    db.query(ForumMember).filter(ForumMember.user_id == uid).delete()
    db.query(ForumPostVote).filter(ForumPostVote.user_id == uid).delete()
    db.query(ForumComment).filter(ForumComment.user_id == uid).delete()

    # Remove the user's posts along with their comments and votes
    for (post_id,) in db.query(ForumPost.id).filter(ForumPost.user_id == uid).all():
        db.query(ForumComment).filter(ForumComment.post_id == post_id).delete()
        db.query(ForumPostVote).filter(ForumPostVote.post_id == post_id).delete()
    db.query(ForumPost).filter(ForumPost.user_id == uid).delete()

    # Remove notifications, activity logs, seen announcements and orders
    db.query(Notification).filter(Notification.user_id == uid).delete()
    db.query(UserActivity).filter(UserActivity.user_id == uid).delete()
    db.query(UserSeenAnnouncement).filter(UserSeenAnnouncement.user_id == uid).delete()
    db.query(NoteOrder).filter(NoteOrder.user_id == uid).delete()

    # Detach announcements that target this user
    db.query(Announcement).filter(Announcement.target_user_id == uid).update(
        {Announcement.target_user_id: None}
    )

    db.delete(u)
    db.commit()
    return {"success": True, "message": "Account deleted"}


@app.get("/users/{user_id}/profile")
def get_user_public_profile(
    user_id: int,
    db: Session = Depends(get_db),
    viewer: User = Depends(get_current_user),
):
    u = db.query(User).filter(User.id == user_id).first()
    if not u:
        raise HTTPException(status_code=404, detail="User not found")
    return serialize_public_profile(u)


@app.patch("/me/public-profile")
def update_public_profile(
    payload: PublicProfileUpdateRequest,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    u = db.query(User).filter(User.id == user.id).first()
    if not u:
        raise HTTPException(status_code=404, detail="User not found")

    updates = {
        "full_name": payload.full_name,
        "phone": payload.phone,
        "email": payload.email,
        "avatar": payload.avatar,
        "bio": payload.bio,
        "whatsapp_link": payload.whatsapp_link,
        "facebook_link": payload.facebook_link,
        "instagram_link": payload.instagram_link,
        "linkedin_link": payload.linkedin_link,
        "x_link": payload.x_link,
        "hide_private_info": payload.hide_private_info,
        "study_year": payload.study_year,
        "study_group": payload.study_group,
    }
    if not any(v is not None for v in updates.values()):
        return {
            "message": "nothing to update",
            "profile": serialize_public_profile(u, include_private=True),
        }

    if payload.full_name is not None:
        u.name = normalize_full_name(payload.full_name)
    if payload.phone is not None:
        u.phone = normalize_phone_optional(payload.phone)
    if payload.email is not None:
        u.email = normalize_email_optional(payload.email)
    if payload.avatar is not None:
        u.avatar = normalize_text_optional(payload.avatar, max_length=2048)
    if payload.bio is not None:
        u.bio = normalize_text_optional(payload.bio, max_length=500)
    if payload.whatsapp_link is not None:
        u.whatsapp_link = normalize_social_link_optional(
            payload.whatsapp_link,
            field_name="WhatsApp",
            allow_phone=True,
        )
    if payload.facebook_link is not None:
        u.facebook_link = normalize_social_link_optional(
            payload.facebook_link,
            field_name="Facebook",
        )
    if payload.instagram_link is not None:
        u.instagram_link = normalize_social_link_optional(
            payload.instagram_link,
            field_name="Instagram",
            allow_username=True,
        )
    if payload.linkedin_link is not None:
        u.linkedin_link = normalize_social_link_optional(
            payload.linkedin_link,
            field_name="LinkedIn",
        )
    if payload.x_link is not None:
        u.x_link = normalize_social_link_optional(
            payload.x_link,
            field_name="X",
            allow_username=True,
        )
    if payload.hide_private_info is not None:
        u.hide_private_info = bool(payload.hide_private_info)

    # 🆕 Study year & group
    if payload.study_year is not None:
        u.study_year = int(payload.study_year)
    if payload.study_group is not None:
        u.study_group = payload.study_group.strip().upper()

    db.commit()
    db.refresh(u)
    return {"message": "updated", "profile": serialize_public_profile(u, include_private=True)}


# ---------- Admin: make user admin ----------
@app.post("/admin/users/make-admin")
def make_admin(
    target_user_id: Optional[int] = None,
    target_university_id: Optional[str] = None,
    db: Session = Depends(get_db),
    owner: User = Depends(require_owner)

):
    if target_user_id is None and (target_university_id is None or not target_university_id.strip()):
        raise HTTPException(
            status_code=400,
            detail="Provide target_user_id or target_university_id",
        )

    if target_user_id is not None:
        u = db.query(User).filter(User.id == target_user_id).first()
    else:
        u = db.query(User).filter(
            User.university_id == target_university_id.strip()
        ).first()
    if not u:
        raise HTTPException(status_code=404, detail="User not found")

    u.is_admin = True
    db.commit()
    db.refresh(u)
    return {
        "message": "User is now admin",
        "user": {
            "id": u.id,
            "university_id": u.university_id,
            "is_admin": u.is_admin,
        },
    }

@app.get("/admin/users")
def list_users(
    page: Optional[int] = Query(None, ge=1),
    page_size: Optional[int] = Query(None, ge=1, le=MAX_PAGE_SIZE),
    search: Optional[str] = Query(None, max_length=100),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    query = db.query(User)

    if search and search.strip():
        term = f"%{search.strip()}%"
        query = query.filter(
            User.name.ilike(term) |
            User.university_id.ilike(term) |
            User.email.ilike(term) |
            User.phone.ilike(term)
        )

    query = query.order_by(User.id.desc())

    if page is None and page_size is None:
        return [_serialize_admin_user(u) for u in _iter_query(query)]

    effective_page = page or 1
    effective_page_size = page_size or DEFAULT_PAGE_SIZE
    total_count = db.query(func.count(User.id)).scalar() or 0
    users = (
        query
        .offset((effective_page - 1) * effective_page_size)
        .limit(effective_page_size)
        .all()
    )
    return _paginated_payload(
        [_serialize_admin_user(u) for u in users],
        page=effective_page,
        page_size=effective_page_size,
        total_count=total_count,
    )


# ---------- Study (User read) ----------
@app.get("/study/subjects/all")
def get_all_subjects(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    subjects_query = (
        db.query(StudySubject)
        .order_by(
            StudySubject.year.asc(),
            StudySubject.term.asc(),
            StudySubject.name.asc(),
        )
    )
    return [
        {"id": s.id, "name": s.name, "year": s.year, "term": s.term}
        for s in _iter_query(subjects_query)
    ]


@app.get("/study/subjects")
def get_subjects(
    year: int = Query(..., ge=1, le=4),
    term: int = Query(..., ge=1, le=2),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    subjects_query = db.query(StudySubject).filter(
        StudySubject.year == year,
        StudySubject.term == term
    ).order_by(StudySubject.name.asc())

    return [{"id": s.id, "name": s.name} for s in _iter_query(subjects_query)]


@app.get("/study/files")
def get_files(
    subject_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    files_query = (
        db.query(StudyFile)
        .filter(StudyFile.subject_id == subject_id)
        .order_by(StudyFile.id.desc())
    )
    return [
        {"id": f.id, "title": f.title, "drive_url": f.drive_url}
        for f in _iter_query(files_query)
    ]


# ---------- Notes ----------
@app.get("/notes")
def list_notes(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    # WHY: Keep payload/page bounded and avoid loading all notes in memory.
    total_count = db.query(func.count(Note.id)).scalar() or 0
    offset = (page - 1) * page_size
    notes = (
        db.query(Note)
        .order_by(Note.created_at.desc())
        .offset(offset)
        .limit(page_size)
        .all()
    )
    return {
        "items": [{
            "id": n.id,
            "subject_name": n.subject_name,
            "doctor_name": n.doctor_name,
            "price": n.price,
            "status": n.status
        } for n in notes],
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }


@app.post("/notes/order")
def create_order(req: OrderRequest, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    full_name = normalize_required_text(
        req.full_name,
        field_name="Full name",
        min_length=2,
        max_length=60,
    )
    phone = normalize_phone_optional(req.phone, required=True)
    seat_number = normalize_seat_number(req.seat_number)

    note = db.query(Note).filter(Note.id == req.note_id).first()
    if not note:
        raise HTTPException(status_code=404, detail="Note not found")

    if note.status != "available":
        raise HTTPException(status_code=400, detail="Note is sold out")

    order = NoteOrder(
        user_id=user.id,
        note_id=req.note_id,
        full_name=full_name,
        phone=phone,
        seat_number=seat_number,
    )
    db.add(order)
    db.commit()
    return {"message": "Order created ✅"}


# ---------- Admin export orders Excel ----------
@app.get("/admin/orders/export")
def export_orders_excel(db: Session = Depends(get_db)):
    orders_query = (
        db.query(NoteOrder)
        .options(joinedload(NoteOrder.user), joinedload(NoteOrder.note))
        .order_by(NoteOrder.created_at.desc())
    )

    wb = openpyxl.Workbook(write_only=True)
    ws = wb.create_sheet(title="Note Orders")


    ws.append([
        "Order ID",
        "University ID",
        "User Name",
        "Note ID",
        "Subject",
        "Doctor",
        "Price",
        "Full Name",
        "Phone",
        "Seat Number",
        "Created At",
    ])

    for o in _iter_query(orders_query, batch_size=100):
        ws.append([
            o.id,
            o.user.university_id if o.user else "",
            o.user.name if o.user else "",
            o.note_id,
            o.note.subject_name if o.note else "",
            o.note.doctor_name if o.note else "",
            o.note.price if o.note else "",
            o.full_name,
            o.phone,
            o.seat_number,
            o.created_at.strftime("%Y-%m-%d %H:%M"),
        ])

    tmp = tempfile.TemporaryFile()
    wb.save(tmp)
    tmp.seek(0)
    

    return StreamingResponse(
        _stream_file_chunks(tmp),
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": "attachment; filename=note_orders.xlsx"},
    )


# ---------- Forum (Reddit-like) ----------
@app.get("/forum/subs")
def list_subs(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    subs_query = db.query(ForumSub).order_by(ForumSub.subject_name.asc())
    subs = list(_iter_query(subs_query))
    if not subs:
        return []

    viewer_is_owner = is_owner_user(user)
    viewer_is_system_admin = bool(user.is_admin)
    sub_ids = [s.id for s in subs]

    post_count_query = (
        db.query(ForumPost.sub_id, func.count(ForumPost.id))
        .filter(ForumPost.sub_id.in_(sub_ids))
        .group_by(ForumPost.sub_id)
    )
    posts_count_by_sub = {row[0]: int(row[1]) for row in _iter_query(post_count_query)}

    member_count_query = (
        db.query(ForumMember.sub_id, func.count(ForumMember.id))
        .filter(ForumMember.sub_id.in_(sub_ids))
        .group_by(ForumMember.sub_id)
    )
    members_count_by_sub = {row[0]: int(row[1]) for row in _iter_query(member_count_query)}

    viewer_membership_query = (
        db.query(ForumMember.sub_id, ForumMember.is_sub_admin)
        .filter(
            ForumMember.user_id == user.id,
            ForumMember.sub_id.in_(sub_ids),
        )
    )
    viewer_membership_rows = list(_iter_query(viewer_membership_query))
    viewer_member_sub_ids = {row[0] for row in viewer_membership_rows}
    viewer_sub_admin_sub_ids = {
        row[0] for row in viewer_membership_rows if bool(row[1])
    }

    result = []
    for s in subs:
        posts_count = posts_count_by_sub.get(s.id, 0)
        members_count = members_count_by_sub.get(s.id, 0)
        is_member = s.id in viewer_member_sub_ids
        viewer_is_sub_admin = s.id in viewer_sub_admin_sub_ids
        can_kick_members = (
            viewer_is_owner or viewer_is_system_admin or viewer_is_sub_admin
        )

        result.append({
            "id": s.id,
            "subject_name": s.subject_name,
            "posts_count": posts_count,
            "members_count": members_count,
            "is_member": is_member,
            "is_owner": viewer_is_owner,
            "is_admin": viewer_is_system_admin,
            "is_sub_admin": viewer_is_sub_admin,
            "can_manage_admins": viewer_is_owner,
            "can_kick_members": can_kick_members,
        })
    return result


@app.post("/forum/subs")
def create_sub(req: SubCreateRequest, db: Session = Depends(get_db)):
    existing = db.query(ForumSub).filter(ForumSub.subject_name == req.subject_name).first()
    if existing:
        raise HTTPException(status_code=400, detail="Sub already exists")
    s = ForumSub(subject_name=req.subject_name)
    db.add(s)
    db.commit()
    return {"message": "Sub created ✅"}


@app.get("/forum/posts")
def list_posts(
    sub_id: int,
    q: Optional[str] = None,
    mine: int = Query(0, ge=0, le=1),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    query = db.query(ForumPost).options(joinedload(ForumPost.user)).filter(
        ForumPost.sub_id == sub_id
    )

    if q:
        query = query.filter(ForumPost.title.contains(q))

    if mine == 1:
        query = query.filter(ForumPost.user_id == user.id)

    posts = (
        query
        .order_by(ForumPost.created_at.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )

    post_ids = [p.id for p in posts]
    comments_count_by_post = {}
    if post_ids:
        comment_rows = (
            db.query(ForumComment.post_id, func.count(ForumComment.id))
            .filter(ForumComment.post_id.in_(post_ids))
            .group_by(ForumComment.post_id)
            .all()
        )
        comments_count_by_post = {row[0]: int(row[1]) for row in comment_rows}

    liked_ids = set()
    if post_ids:
        liked_rows = db.query(ForumPostVote.post_id).filter(
            ForumPostVote.user_id == user.id,
            ForumPostVote.post_id.in_(post_ids)
        ).all()
        liked_ids = {row[0] for row in liked_rows}

    author_ids = list({p.user_id for p in posts})
    sub_admin_user_ids = set()
    if author_ids:
        sub_admin_rows = db.query(ForumMember.user_id).filter(
            ForumMember.sub_id == sub_id,
            ForumMember.is_sub_admin == True,
            ForumMember.user_id.in_(author_ids),
        ).all()
        sub_admin_user_ids = {row[0] for row in sub_admin_rows}

    result = []
    viewer_can_moderate = can_moderate_sub(db=db, user=user, sub_id=sub_id)
    for p in posts:
        comments_count = comments_count_by_post.get(p.id, 0)
        can_delete = (p.user_id == user.id) or viewer_can_moderate
        author = p.user
        result.append({
            "id": p.id,
            "title": p.title,
            "body": p.body,
            "upvotes": p.upvotes,
            "comments_count": comments_count,
            "created_at": p.created_at,
            "author_id": p.user_id,
            "author_name": author.name if author else "",
            "author_avatar": author.avatar if author else None,
            "author_is_owner": is_owner_user(author) if author else False,
            "author_is_admin": bool(author.is_admin) if author else False,
            "author_is_sub_admin": p.user_id in sub_admin_user_ids,
            "user_name": author.name if author else "",
            "is_owner": p.user_id == user.id,
            "can_delete": can_delete,
            "is_liked": p.id in liked_ids,   # <-- ده المهم
        })

    return result





@app.post("/forum/posts")
def create_post(req: PostCreateRequest, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    title = normalize_required_text(
        req.title,
        field_name="Post title",
        min_length=2,
        max_length=120,
    )
    body = normalize_required_text(
        req.body,
        field_name="Post body",
        min_length=2,
        max_length=4000,
    )

    sub = db.query(ForumSub).filter(ForumSub.id == req.sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    member = db.query(ForumMember).filter(
        ForumMember.sub_id == req.sub_id,
        ForumMember.user_id == user.id,
    ).first()
    if not member:
        raise HTTPException(status_code=403, detail="Only group members can create posts")

    post = ForumPost(
        sub_id=req.sub_id,
        user_id=user.id,
        title=title,
        body=body
    )
    db.add(post)
    db.commit()
    return {"message": "Post created ✅"}


@app.get("/forum/comments")
def list_comments(post_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    post = db.query(ForumPost).filter(ForumPost.id == post_id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    viewer_can_moderate = can_moderate_sub(db=db, user=user, sub_id=post.sub_id)

    comments = (
        db.query(ForumComment)
        .options(joinedload(ForumComment.user))
        .filter(ForumComment.post_id == post_id)
        .order_by(ForumComment.created_at.asc())
    )
    return [{
        "id": c.id,
        "body": c.body,
        "created_at": c.created_at,
        "parent_comment_id": c.parent_comment_id,
        "author_id": c.user_id,
        "author_name": c.user.name if c.user else "",
        "author_avatar": c.user.avatar if c.user else None,
        "user_name": c.user.name if c.user else "",
        "is_owner": c.user_id == user.id,
        "can_delete": (c.user_id == user.id) or viewer_can_moderate,
    } for c in _iter_query(comments)]



@app.post("/forum/comments")
def create_comment(req: CommentCreateRequest, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    body = normalize_required_text(
        req.body,
        field_name="Comment",
        min_length=1,
        max_length=1500,
    )

    post = db.query(ForumPost).filter(ForumPost.id == req.post_id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")

    if req.parent_comment_id is not None:
        parent = (
            db.query(ForumComment)
            .filter(
                ForumComment.id == req.parent_comment_id,
                ForumComment.post_id == req.post_id,
            )
            .first()
        )
        if not parent:
            raise HTTPException(status_code=400, detail="Parent comment not found")

    comment = ForumComment(
        post_id=req.post_id,
        user_id=user.id,
        body=body,
        parent_comment_id=req.parent_comment_id,
    )
    db.add(comment)
    db.commit()
    db.refresh(comment)

    return {"message": "Comment added ✅", "id": comment.id}

@app.delete("/forum/posts/{post_id}")
def delete_post(
    post_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    post = db.query(ForumPost).filter(ForumPost.id == post_id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    if post.user_id != user.id and not can_moderate_sub(db=db, user=user, sub_id=post.sub_id):
        raise HTTPException(status_code=403, detail="Not allowed")

    db.query(ForumComment).filter(ForumComment.post_id == post_id).delete()
    db.query(ForumPostVote).filter(ForumPostVote.post_id == post_id).delete()
    db.delete(post)
    db.commit()
    return {"message": "Post deleted"}
def _collect_descendant_comment_ids(db: Session, root_id: int) -> list[int]:
    all_ids = [root_id]
    frontier = [root_id]

    while frontier:
        child_query = db.query(ForumComment.id).filter(
            ForumComment.parent_comment_id.in_(frontier)
        )
        child_ids = [row[0] for row in _iter_query(child_query)]
        if not child_ids:
            break
        all_ids.extend(child_ids)
        frontier = child_ids

    return all_ids


@app.delete("/forum/comments/{comment_id}")
def delete_comment(
    comment_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    c = db.query(ForumComment).filter(ForumComment.id == comment_id).first()
    if not c:
        raise HTTPException(status_code=404, detail="Comment not found")
    post = db.query(ForumPost).filter(ForumPost.id == c.post_id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    if c.user_id != user.id and not can_moderate_sub(db=db, user=user, sub_id=post.sub_id):
        raise HTTPException(status_code=403, detail="Not allowed")

    ids_to_delete = _collect_descendant_comment_ids(db, comment_id)

    db.query(ForumComment).filter(
        ForumComment.id.in_(ids_to_delete)
    ).delete(synchronize_session=False)

    db.commit()
    return {"message": "Comment thread deleted ✅", "deleted_count": len(ids_to_delete)}


@app.post("/forum/join")
def join_sub(
    sub_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    sub = db.query(ForumSub).filter(ForumSub.id == sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    existing = db.query(ForumMember).filter(
        ForumMember.sub_id == sub_id,
        ForumMember.user_id == user.id,
    ).first()
    if existing:
        members_count = db.query(ForumMember).filter(ForumMember.sub_id == sub_id).count()
        return {"message": "Already joined", "members": members_count}

    db.add(ForumMember(sub_id=sub_id, user_id=user.id))
    db.commit()
    members_count = db.query(ForumMember).filter(ForumMember.sub_id == sub_id).count()
    return {"message": "Joined", "members": members_count}


@app.post("/forum/leave")
def leave_sub(
    sub_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    existing = db.query(ForumMember).filter(
        ForumMember.sub_id == sub_id,
        ForumMember.user_id == user.id,
    ).first()
    if not existing:
        members_count = db.query(ForumMember).filter(ForumMember.sub_id == sub_id).count()
        return {"message": "Not a member", "members": members_count}

    db.delete(existing)
    db.commit()
    members_count = db.query(ForumMember).filter(ForumMember.sub_id == sub_id).count()
    return {"message": "Left", "members": members_count}


@app.get("/forum/members")
def list_members(
    sub_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    sub = db.query(ForumSub).filter(ForumSub.id == sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    members_query = (
        db.query(ForumMember)
        .options(joinedload(ForumMember.user))
        .filter(ForumMember.sub_id == sub_id)
        .order_by(ForumMember.joined_at.desc())
    )
    members = sorted(
        _iter_query(members_query),
        key=lambda m: (
            0
            if is_owner_user(m.user)
            else 1
            if ((m.user and bool(m.user.is_admin)) or bool(m.is_sub_admin))
            else 2
        ),
    )

    return [{
        "user_id": m.user_id,
        "name": m.user.name if m.user else "",
        "avatar": m.user.avatar if m.user else None,
        "university_id": m.user.university_id if m.user else None,
        "is_admin": bool(m.user.is_admin) if m.user else False,
        "is_owner": is_owner_user(m.user) if m.user else False,
        "is_sub_admin": bool(m.is_sub_admin),
        "joined_at": m.joined_at,
        "is_me": m.user_id == user.id,
    } for m in members]


@app.delete("/forum/subs/{sub_id}/members/{target_user_id}")
def kick_member_from_sub(
    sub_id: int,
    target_user_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    sub = db.query(ForumSub).filter(ForumSub.id == sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    if not can_moderate_sub(db=db, user=user, sub_id=sub_id):
        raise HTTPException(status_code=403, detail="Not allowed")

    if target_user_id == user.id:
        raise HTTPException(status_code=400, detail="Use leave to remove yourself")

    member = db.query(ForumMember).filter(
        ForumMember.sub_id == sub_id,
        ForumMember.user_id == target_user_id,
    ).first()
    if not member:
        raise HTTPException(status_code=404, detail="Member not found in this group")

    target_user = db.query(User).filter(User.id == target_user_id).first()
    if target_user and is_owner_user(target_user) and not is_owner_user(user):
        raise HTTPException(status_code=403, detail="Owner cannot be removed")

    db.delete(member)
    db.commit()

    members_count = db.query(ForumMember).filter(ForumMember.sub_id == sub_id).count()
    return {
        "message": "Member removed from group",
        "sub_id": sub_id,
        "user_id": target_user_id,
        "members": members_count,
    }


@app.post("/forum/subs/{sub_id}/admins/assign")
def assign_sub_admin(
    sub_id: int,
    target_user_id: int,
    db: Session = Depends(get_db),
    owner: User = Depends(require_owner),
):
    sub = db.query(ForumSub).filter(ForumSub.id == sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    member = db.query(ForumMember).filter(
        ForumMember.sub_id == sub_id,
        ForumMember.user_id == target_user_id,
    ).first()
    if not member:
        raise HTTPException(
            status_code=404,
            detail="User must join this group before assigning admin role",
        )

    member.is_sub_admin = True
    db.commit()
    db.refresh(member)

    return {
        "message": "Group admin assigned",
        "sub_id": sub_id,
        "user_id": member.user_id,
        "is_sub_admin": bool(member.is_sub_admin),
    }


@app.post("/forum/subs/{sub_id}/admins/revoke")
def revoke_sub_admin(
    sub_id: int,
    target_user_id: int,
    db: Session = Depends(get_db),
    owner: User = Depends(require_owner),
):
    sub = db.query(ForumSub).filter(ForumSub.id == sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    member = db.query(ForumMember).filter(
        ForumMember.sub_id == sub_id,
        ForumMember.user_id == target_user_id,
    ).first()
    if not member:
        raise HTTPException(status_code=404, detail="Member not found in this group")

    member.is_sub_admin = False
    db.commit()
    db.refresh(member)

    return {
        "message": "Group admin removed",
        "sub_id": sub_id,
        "user_id": member.user_id,
        "is_sub_admin": bool(member.is_sub_admin),
    }


@app.post("/forum/upvote")
def upvote_post(
    post_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    post = db.query(ForumPost).filter(ForumPost.id == post_id).first()
    if not post:
        raise HTTPException(status_code=404)

    existing = db.query(ForumPostVote).filter(
        ForumPostVote.post_id == post_id,
        ForumPostVote.user_id == user.id
    ).first()

    if existing:
        return {
            "message": "Already upvoted",
            "upvotes": post.upvotes,
            "is_liked": True
        }

    db.add(ForumPostVote(post_id=post_id, user_id=user.id))
    post.upvotes += 1
    db.commit()

    return {
        "message": "Upvoted",
        "upvotes": post.upvotes,
        "is_liked": True
    }




# ---------- Notifications (Inbox only) ----------
def _serialize_notification(n: Notification, include_user: bool = False):
    data = {
        "id": n.id,
        "user_id": n.user_id,
        "title": n.title,
        "message": n.message,
        "is_read": n.is_read,
        "type": getattr(n, "type", None) or "notification",
        "status": getattr(n, "status", None) or ("read" if n.is_read else "unread"),
        "expires_at": n.expires_at.isoformat() if getattr(n, "expires_at", None) else None,
        "link_url": getattr(n, "link_url", None),
        "link_label": getattr(n, "link_label", None),
        "created_at": n.created_at.isoformat() if n.created_at else None,
    }
    if include_user and n.user:
        data["user"] = {
            "id": n.user.id,
            "university_id": n.user.university_id,
            "name": n.user.name,
        }
    return data


def _publish_notification(user_id: int, payload: dict):
    streams = list(notification_streams.get(user_id, set()))
    for queue in streams:
        try:
            queue.put_nowait(payload)
        except asyncio.QueueFull:
            pass


def _serialize_popup_message(n: Notification, include_user: bool = False):
    data = _serialize_notification(n, include_user=include_user)
    data["type"] = "popup"
    return data


def _publish_popup_message(user_id: int, payload: dict):
    streams = list(popup_message_streams.get(user_id, set()))
    for queue in streams:
        try:
            queue.put_nowait(payload)
        except asyncio.QueueFull:
            pass


@app.get("/notifications")
def list_notifications(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    # WHY: User inbox can grow large; page queries prevent heavy responses.
    base_query = db.query(Notification).filter(
        Notification.user_id == user.id,
        Notification.type != "popup",
    )
    total_count = base_query.with_entities(func.count(Notification.id)).scalar() or 0
    offset = (page - 1) * page_size
    items = (
        base_query
        .order_by(Notification.created_at.desc())
        .offset(offset)
        .limit(page_size)
        .all()
    )
    return {
        "items": [_serialize_notification(n) for n in items],
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }


@app.get("/notifications/stream")
async def stream_notifications(
    request: Request,
    user: User = Depends(get_current_user),
):
    queue: asyncio.Queue = asyncio.Queue(maxsize=20)
    notification_streams.setdefault(user.id, set()).add(queue)

    async def event_generator():
        try:
            yield "event: ready\ndata: {}\n\n"
            while True:
                if await request.is_disconnected():
                    break
                try:
                    payload = await asyncio.wait_for(queue.get(), timeout=25)
                    yield f"event: notification\ndata: {json.dumps(payload)}\n\n"
                except asyncio.TimeoutError:
                    yield "event: ping\ndata: {}\n\n"
        finally:
            streams = notification_streams.get(user.id)
            if streams is not None:
                streams.discard(queue)
                if not streams:
                    notification_streams.pop(user.id, None)

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


@app.post("/notifications/read")
def mark_read(notification_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    n = db.query(Notification).filter(Notification.id == notification_id, Notification.user_id == user.id).first()
    if not n:
        raise HTTPException(status_code=404, detail="Notification not found")

    n.is_read = True
    n.status = "read"
    db.commit()
    return {"message": "Marked as read ✅"}


@app.post("/admin/notify")
async def admin_notify(
    req: NotificationCreateRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    target = db.query(User).filter(User.id == req.user_id).first()

    if not target:
        raise HTTPException(status_code=404, detail="User not found")

    n = Notification(
        user_id=target.id,   # مهم جدًا
        title=req.title,
        message=req.message,
        is_read=False,
        type="notification",
        status="unread",
    )
    db.add(n)
    db.commit()
    db.refresh(n)
    _publish_notification(target.id, _serialize_notification(n))

    return {"message": "Notification sent", "notification": _serialize_notification(n)}


@app.get("/admin/notifications")
def admin_list_notifications(
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=50),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    query = (
        db.query(Notification)
        .options(joinedload(Notification.user))
        .filter(Notification.type != "popup")
    )
    total_count = query.with_entities(func.count(Notification.id)).scalar() or 0
    items = (
        query
        .order_by(Notification.created_at.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )
    return {
        "items": [_serialize_notification(n, include_user=True) for n in items],
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }


@app.delete("/admin/notifications/{notification_id}")
def admin_delete_notification(
    notification_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    n = db.query(Notification).filter(Notification.id == notification_id).first()
    if not n:
        raise HTTPException(status_code=404, detail="Notification not found")

    db.delete(n)
    db.commit()
    return {"message": "Notification deleted ✅"}


@app.get("/popup-messages")
def list_popup_messages(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    now = datetime.utcnow()
    items = (
        db.query(Notification)
        .filter(
            Notification.user_id == user.id,
            Notification.type == "popup",
            Notification.status == "unread",
            ((Notification.expires_at == None) | (Notification.expires_at > now)),
        )
        .order_by(Notification.created_at.asc())
        .all()
    )
    return {"items": [_serialize_popup_message(n) for n in items]}


@app.get("/popup-messages/stream")
async def stream_popup_messages(
    request: Request,
    user: User = Depends(get_current_user),
):
    queue: asyncio.Queue = asyncio.Queue(maxsize=20)
    popup_message_streams.setdefault(user.id, set()).add(queue)

    async def event_generator():
        try:
            yield "event: ready\ndata: {}\n\n"
            while True:
                if await request.is_disconnected():
                    break
                try:
                    payload = await asyncio.wait_for(queue.get(), timeout=25)
                    yield f"event: popup\ndata: {json.dumps(payload)}\n\n"
                except asyncio.TimeoutError:
                    yield "event: ping\ndata: {}\n\n"
        finally:
            streams = popup_message_streams.get(user.id)
            if streams is not None:
                streams.discard(queue)
                if not streams:
                    popup_message_streams.pop(user.id, None)

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


@app.post("/popup-messages/{message_id}/read")
def mark_popup_message_read(
    message_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    message = (
        db.query(Notification)
        .filter(
            Notification.id == message_id,
            Notification.user_id == user.id,
            Notification.type == "popup",
        )
        .first()
    )
    if not message:
        raise HTTPException(status_code=404, detail="Popup message not found")

    message.is_read = True
    message.status = "read"
    db.commit()
    return {"message": "Popup message marked as read"}


@app.post("/admin/popup-messages")
async def admin_create_popup_message(
    req: PopupMessageCreateRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    target = db.query(User).filter(User.id == req.user_id).first()
    if not target:
        raise HTTPException(status_code=404, detail="User not found")

    message_text = req.message.strip()
    if not message_text:
        raise HTTPException(status_code=400, detail="Message is required")
    if req.expires_at is not None:
        now = datetime.now(timezone.utc) if req.expires_at.tzinfo else datetime.utcnow()
        if req.expires_at <= now:
            raise HTTPException(status_code=400, detail="Expiration time must be in the future")
    link_url = _clean_optional(req.link_url)
    link_label = _clean_optional(req.link_label)
    if link_url and not (link_url.startswith("http://") or link_url.startswith("https://")):
        raise HTTPException(status_code=400, detail="Link URL must start with http:// or https://")
    if bool(link_url) != bool(link_label):
        raise HTTPException(status_code=400, detail="Link URL and link label must be provided together")

    popup = Notification(
        user_id=target.id,
        title="Popup Message",
        message=message_text,
        is_read=False,
        type="popup",
        status="unread",
        expires_at=req.expires_at,
        link_url=link_url,
        link_label=link_label,
    )
    db.add(popup)
    db.commit()
    db.refresh(popup)

    payload = _serialize_popup_message(popup)
    _publish_popup_message(target.id, payload)
    return {"message": "Popup message sent", "popup": payload}


@app.get("/admin/popup-messages")
def admin_list_popup_messages(
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=50),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    query = (
        db.query(Notification)
        .options(joinedload(Notification.user))
        .filter(Notification.type == "popup")
    )
    total_count = query.with_entities(func.count(Notification.id)).scalar() or 0
    items = (
        query
        .order_by(Notification.created_at.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )
    return {
        "items": [_serialize_popup_message(n, include_user=True) for n in items],
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }

# ✅ ===== FIRST ADMIN SETUP (ONE TIME) =====
# ---------- Announcements (Popup) ----------
@app.get("/announcements/me")
def announcements_me(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    now = datetime.utcnow()

    rows = db.execute(
        text(
            """
            select a.id, a.title, a.message, a.link_url, a.link_label, a.starts_at, a.ends_at, a.is_force, a.priority, a.created_at
            from announcements a
            where a.starts_at <= :now
              and (a.ends_at is null or a.ends_at > :now)
              and a.target_type = 'user'
              and a.target_user_id = :uid
              and not exists (
                select 1
                from user_seen_announcements s
                where s.user_id = :uid and s.announcement_id = a.id
              )

            union all

            select a.id, a.title, a.message, a.link_url, a.link_label, a.starts_at, a.ends_at, a.is_force, a.priority, a.created_at
            from announcements a
            where a.starts_at <= :now
              and (a.ends_at is null or a.ends_at > :now)
              and a.target_type = 'all'
              and not exists (
                select 1
                from user_seen_announcements s
                where s.user_id = :uid and s.announcement_id = a.id
              )

            order by starts_at desc
            limit 1
            """
        ),
        {"uid": user.id, "now": now},
    ).mappings().all()

    return {"items": [dict(r) for r in rows]}


@app.post("/announcements/{announcement_id}/seen")
def announcement_seen(
    announcement_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    exists_row = db.execute(
        text("select 1 from announcements where id = :id limit 1"),
        {"id": announcement_id},
    ).first()
    if not exists_row:
        raise HTTPException(status_code=404, detail="Announcement not found")

    db.execute(
        text(
            """
            insert into user_seen_announcements (user_id, announcement_id)
            values (:uid, :aid)
            on conflict do nothing
            """
        ),
        {"uid": user.id, "aid": announcement_id},
    )
    db.commit()
    return {"ok": True}


@app.post("/admin/announcements")
def admin_create_announcement(
    payload: CreateAnnouncementRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    target_user_id = None
    if payload.target_type == "user":
        username = (payload.target_username or "").strip()
        if not username:
            raise HTTPException(status_code=400, detail="target_username is required")

        target = db.query(User).filter(User.university_id == username).first()
        if not target:
            raise HTTPException(status_code=404, detail="User not found")
        target_user_id = target.id

    starts_at = payload.starts_at or datetime.utcnow()
    is_force = bool(payload.is_force) if payload.is_force is not None else False
    priority = int(payload.priority) if payload.priority is not None else 0

    link_url = normalize_optional_url(payload.link_url, field_name="link_url")
    link_label = (payload.link_label or "").strip() or None
    if link_url and not link_label:
        link_label = "اضغط هنا"

    a = Announcement(
        target_type=payload.target_type,
        target_user_id=target_user_id,
        title=payload.title.strip(),
        message=payload.message.strip(),
        link_url=link_url,
        link_label=link_label,
        starts_at=starts_at,
        ends_at=payload.ends_at,
        created_by=admin.id,
        is_force=is_force,
        priority=priority,
    )
    db.add(a)
    db.commit()
    db.refresh(a)
    return {"id": a.id}


@app.post("/setup/first-admin")
def setup_first_admin(secret: str, university_id: str, db: Session = Depends(get_db)):
    """
    Use once:
    /setup/first-admin?secret=YOUR_SECRET&university_id=YOUR_ID
    """
    # غيره لحاجة انت بس اللي تعرفها
    SETUP_SECRET = os.environ["SETUP_SECRET"]

    if secret != SETUP_SECRET:
        raise HTTPException(status_code=403, detail="Wrong secret")

    user = db.query(User).filter(User.university_id == university_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    # لو فيه Admin موجود خلاص نقفلها
    any_admin = db.query(User).filter(User.is_admin == True).first()
    if any_admin:
        raise HTTPException(status_code=400, detail="Admin already exists")

    user.is_admin = True
    db.commit()
    return {"message": f"{user.name} is now the FIRST admin ✅"}

# ---------- Admin: add subjects/files (NO SQLAdmin form) ----------
@app.post("/admin/study/subject")
def admin_add_subject(req: SubjectCreateRequest, db: Session = Depends(get_db)):
    s = StudySubject(year=req.year, term=req.term, name=req.name)
    db.add(s)
    db.commit()
    db.refresh(s),
    admin: User = Depends(require_admin)

    return {"message": "Subject added ✅", "id": s.id}


@app.post("/admin/study/file")
def admin_add_file(req: FileCreateRequest, db: Session = Depends(get_db)):
    subject = db.query(StudySubject).filter(StudySubject.id == req.subject_id).first()
    if not subject:
        raise HTTPException(status_code=404, detail="Subject not found")

    f = StudyFile(subject_id=req.subject_id, title=req.title, drive_url=req.drive_url)
    db.add(f)
    db.commit()
    db.refresh(f),
    admin: User = Depends(require_admin)

    return {"message": "File added ✅", "id": f.id}
# ==========================
# ADMIN ADD (NO SQLADMIN FORMS)
# ==========================

@app.post("/admin/study/subject/add")
def add_subject(req: SubjectCreateRequest, db: Session = Depends(get_db)):
    # مؤقتًا بدون توكن علشان تخلص شغلك
    s = StudySubject(year=req.year, term=req.term, name=req.name)
    db.add(s)
    db.commit()
    db.refresh(s),
    admin: User = Depends(require_admin)

    return {"ok": True, "id": s.id, "year": s.year, "term": s.term, "name": s.name}


@app.post("/admin/study/file/add")
def add_file(req: FileCreateRequest, db: Session = Depends(get_db)):
    subject = db.query(StudySubject).filter(StudySubject.id == req.subject_id).first()
    if not subject:
        raise HTTPException(status_code=404, detail="Subject not found")

    f = StudyFile(subject_id=req.subject_id, title=req.title, drive_url=req.drive_url)
    db.add(f)
    db.commit()
    db.refresh(f),
    admin: User = Depends(require_admin)

    return {"ok": True, "id": f.id}


@app.post("/admin/notes/add")
def add_note(req: NoteCreateRequest, db: Session = Depends(get_db)):
    n = Note(
        subject_name=req.subject_name,
        doctor_name=req.doctor_name,
        price=req.price,
        status=req.status
    )
    db.add(n)
    db.commit()
    db.refresh(n),
    admin: User = Depends(require_admin)

    return {"ok": True, "id": n.id}
# ==========================
# FORUM SUBS (NO SQLADMIN FORMS)
# ==========================

@app.post("/admin/forum/sub/add")
def add_forum_sub(req: SubCreateRequest, db: Session = Depends(get_db)):
    # مؤقتًا بدون توكن علشان تخلص بسرعة
    existing = db.query(ForumSub).filter(ForumSub.subject_name == req.subject_name).first()
    if existing:
        return {"ok": True, "id": existing.id, "subject_name": existing.subject_name}

    s = ForumSub(subject_name=req.subject_name)
    db.add(s)
    db.commit()
    db.refresh(s),
    admin: User = Depends(require_admin)

    return {"ok": True, "id": s.id, "subject_name": s.subject_name}
    
@app.post("/admin/forum/seed-subs")
def seed_forum_subs(db: Session = Depends(get_db)):
    """
    يعمل Forum Subs تلقائي لكل Study Subject موجود
    """
    subjects_query = db.query(StudySubject).order_by(StudySubject.id.asc())
    existing_names = {
        row[0]
        for row in _iter_query(db.query(ForumSub.subject_name))
        if row[0]
    }
    created = 0

    for subj in _iter_query(subjects_query):
        name = subj.name.strip()
        if not name:
            continue

        if name in existing_names:
            continue

        db.add(ForumSub(subject_name=name))
        existing_names.add(name)
        created += 1


    db.commit()
    return {"ok": True, "created": created}

# ---------- setup admin dashboard ----------
# ===================== PROFILE =====================
@app.get("/me")
def me(user: User = Depends(get_current_user)):
    return serialize_public_profile(user, include_private=True)

@app.delete("/me")
def delete_me(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return delete_my_account(user=user, db=db)

@app.patch("/me")
def update_me(
    payload: UpdateProfileRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    u = db.query(User).filter(
        User.id == user.id
    ).first()

    if not u:
        raise HTTPException(status_code=404, detail="User not found")

    updated = False

    payload_full_name = getattr(payload, "full_name", None)
    payload_name = getattr(payload, "name", None)
    payload_phone = getattr(payload, "phone", None)
    payload_email = getattr(payload, "email", None)
    payload_avatar = getattr(payload, "avatar", None)

    if payload_full_name is not None or payload_name is not None:
        u.name = normalize_full_name(
            payload_full_name if payload_full_name is not None else payload_name
        )
        updated = True

    if payload_phone is not None:
        u.phone = normalize_phone_optional(payload_phone)
        updated = True

    if payload_email is not None:
        u.email = normalize_email_optional(payload_email)
        updated = True

    if payload_avatar is not None:
        u.avatar = normalize_text_optional(payload_avatar, max_length=2048)
        updated = True

    if not updated:
        return {"message": "nothing to update"}

    db.commit()
    db.refresh(u)

    return {
        "message": "updated",
        "user": {
            "full_name": u.name,
            "phone": u.phone,
            "email": u.email,
            "seat_number": u.seat_number,
            "university_id": u.university_id,
            "avatar": u.avatar,
        }
    }


# ===================== FORGOT PASSWORD =====================
@app.post("/auth/forgot-password")
def forgot_password(
    payload: ForgotPasswordRequest,
    db: Session = Depends(get_db)
):
    phone = normalize_phone_optional(payload.phone, required=True)
    user = db.execute(
        "SELECT * FROM users WHERE phone = :phone",
        {"phone": phone}
    ).mappings().first()

    if not user:
        raise HTTPException(status_code=404, detail="Phone not found")

    code = str(secrets.randbelow(900000) + 100000)  # 6 digits
    expires_at = int(time.time()) + 10 * 60         # 10 minutes

    db.execute(
        """
        INSERT INTO otp_codes (phone, code, expires_at, verified)
        VALUES (:phone, :code, :expires_at, 0)
        """,
        {
            "phone": phone,
            "code": code,
            "expires_at": expires_at
        }
    )

    db.commit()

    # مؤقتًا لحد SMS
    return {
        "message": "OTP sent",
        "otp_dev_only": code
    }



@app.post("/auth/verify-otp")
def verify_otp(
    payload: VerifyOtpRequest,
    db: Session = Depends(get_db)
):
    phone = normalize_phone_optional(payload.phone, required=True)
    code = normalize_required_text(
        payload.code,
        field_name="OTP code",
        min_length=6,
        max_length=6,
    )
    if not code.isdigit():
        raise HTTPException(status_code=400, detail="OTP code must be 6 digits")

    otp = db.execute(
        """
        SELECT * FROM otp_codes
        WHERE phone = :phone AND code = :code
        ORDER BY id DESC LIMIT 1
        """,
        {
            "phone": phone,
            "code": code
        }
    ).mappings().first()

    if not otp:
        raise HTTPException(status_code=400, detail="Invalid code")

    if int(time.time()) > int(otp["expires_at"]):
        raise HTTPException(status_code=400, detail="Code expired")

    reset_token = secrets.token_urlsafe(32)

    db.execute(
        """
        UPDATE otp_codes
        SET verified = 1, reset_token = :token
        WHERE id = :id
        """,
        {
            "token": reset_token,
            "id": otp["id"]
        }
    )

    db.commit()

    return {
        "message": "verified",
        "reset_token": reset_token
    }



@app.post("/auth/reset-password")
def reset_password(
    payload: ResetPasswordRequest,
    db: Session = Depends(get_db)
):
    reset_token = normalize_required_text(
        payload.reset_token,
        field_name="Reset token",
        min_length=16,
        max_length=255,
    )
    new_password = normalize_password(payload.new_password)

    otp = db.execute(
        """
        SELECT * FROM otp_codes
        WHERE reset_token = :token AND verified = 1
        ORDER BY id DESC LIMIT 1
        """,
        {"token": reset_token}
    ).mappings().first()

    if not otp:
        raise HTTPException(status_code=400, detail="Invalid reset token")

    user = db.query(User).filter(User.phone == otp["phone"]).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    user.hashed_password = pwd_context.hash(new_password)
    db.commit()

    return {"message": "password updated"}
    
@app.get("/admin/dashboard/stats")
def dashboard_stats(
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    now = datetime.utcnow()
    today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    week_start = today_start - timedelta(days=now.weekday())
    month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)

    total_users = db.query(User).count()
    admin_users = db.query(User).filter(User.is_admin == True).count()
    new_users_today = db.query(User).count()  # no created_at on User — approximate with total
    total_admins = admin_users

    total_notes = db.query(Note).count()
    available_notes = db.query(Note).filter(Note.status == "available").count()
    sold_notes = db.query(Note).filter(Note.status == "sold_out").count()

    total_orders = db.query(NoteOrder).count()
    orders_today = db.query(NoteOrder).filter(NoteOrder.created_at >= today_start).count()
    orders_this_week = db.query(NoteOrder).filter(NoteOrder.created_at >= week_start).count()
    orders_this_month = db.query(NoteOrder).filter(NoteOrder.created_at >= month_start).count()

    total_posts = db.query(ForumPost).count()
    posts_today = db.query(ForumPost).filter(ForumPost.created_at >= today_start).count()
    total_comments = db.query(ForumComment).count()
    total_votes = db.query(ForumPostVote).count()
    total_subs = db.query(ForumSub).count()

    total_subjects = db.query(StudySubject).count()
    total_files = db.query(StudyFile).count()

    total_notifications = db.query(Notification).count()
    unread_notifications = db.query(Notification).filter(Notification.is_read == False).count()

    total_announcements = db.query(Announcement).count()

    # Recent activity
    recent_orders_count = db.query(NoteOrder).count()
    recent_users = db.query(User).order_by(User.id.desc()).limit(5).all()
    recent_posts = db.query(ForumPost).order_by(ForumPost.created_at.desc()).limit(5).all()
    recent_orders = db.query(NoteOrder).order_by(NoteOrder.created_at.desc()).limit(5).all()

    # Study year distribution
    year_dist = {}
    for y in range(1, 5):
        year_dist[str(y)] = db.query(User).filter(User.study_year == y).count()

    # Group distribution
    group_dist = {}
    for g in ["A", "B", "C", "D"]:
        group_dist[g] = db.query(User).filter(User.study_group == g).count()

    def _u(u):
        return {
            "id": u.id,
            "name": u.name,
            "university_id": u.university_id,
            "avatar": u.avatar,
            "is_admin": u.is_admin,
            "study_year": u.study_year,
            "study_group": u.study_group,
        }

    def _p(p):
        return {
            "id": p.id,
            "title": p.title,
            "user_name": p.user.name if p.user else None,
            "upvotes": p.upvotes,
            "created_at": p.created_at.isoformat() if p.created_at else None,
        }

    def _o(o):
        return {
            "id": o.id,
            "full_name": o.full_name,
            "note_id": o.note_id,
            "seat_number": o.seat_number,
            "created_at": o.created_at.isoformat() if o.created_at else None,
        }

    return {
        "users": total_users,
        "admins": total_admins,
        "notes": total_notes,
        "available_notes": available_notes,
        "sold_notes": sold_notes,
        "orders": total_orders,
        "orders_today": orders_today,
        "orders_this_week": orders_this_week,
        "orders_this_month": orders_this_month,
        "posts": total_posts,
        "posts_today": posts_today,
        "comments": total_comments,
        "votes": total_votes,
        "subs": total_subs,
        "subjects": total_subjects,
        "files": total_files,
        "notifications": total_notifications,
        "unread_notifications": unread_notifications,
        "announcements": total_announcements,
        "year_distribution": year_dist,
        "group_distribution": group_dist,
        "recent_users": [_u(u) for u in recent_users],
        "recent_posts": [_p(p) for p in recent_posts],
        "recent_orders": [_o(o) for o in recent_orders],
    }
@app.delete("/admin/notes/{note_id}")
def delete_note(
    note_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    note = db.query(Note).filter(Note.id == note_id).first()

    if not note:
        raise HTTPException(status_code=404, detail="Note not found")

    db.delete(note)
    db.commit()

    return {"message": "Note deleted successfully"}

# WHY: Keep one canonical admin delete route for posts to avoid override ambiguity.
@app.delete("/admin/forum/posts/{post_id}")
def admin_delete_forum_post(
    post_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    post = db.query(ForumPost).filter(ForumPost.id == post_id).first()

    if not post:
        raise HTTPException(status_code=404, detail="Post not found")

    # delete comments first (important)
    db.query(ForumComment).filter(
        ForumComment.post_id == post_id
    ).delete()
    db.query(ForumPostVote).filter(ForumPostVote.post_id == post_id).delete()

    db.delete(post)
    db.commit()

    return {"message": "Post deleted successfully"}
# WHY: Keep one canonical admin list route for posts to keep response shape stable.
@app.get("/admin/forum/posts")
def admin_get_all_forum_posts(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    total_count = db.query(func.count(ForumPost.id)).scalar() or 0
    offset = (page - 1) * page_size
    posts = (
        db.query(ForumPost)
        .options(joinedload(ForumPost.user))
        .order_by(ForumPost.created_at.desc())
        .offset(offset)
        .limit(page_size)
        .all()
    )

    return {
        "items": [
            {
                "id": p.id,
                "title": p.title,
                "body": p.body,
                "user_id": p.user_id,
                "user_name": p.user.name if p.user else "",
                "sub_id": p.sub_id,
                "created_at": p.created_at,
            }
            for p in posts
        ],
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }
@app.delete("/admin/study/file/{file_id}")
def delete_file(
    file_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    file = db.query(StudyFile).filter(StudyFile.id == file_id).first()

    if not file:
        raise HTTPException(status_code=404, detail="File not found")

    db.delete(file)
    db.commit()

    return {"message": "File deleted"}
@app.delete("/schedule/{item_id}")
def delete_schedule_item(
    item_id: int,
    db: Session = Depends(get_db)
):
    result = db.execute(
        text("DELETE FROM schedules WHERE id = :id"),
        {"id": item_id}
    )

    if result.rowcount == 0:
        raise HTTPException(status_code=404, detail="Item not found")

    db.commit()
    return {"message": "schedule item deleted"}
@app.get("/admin/orders")
def admin_get_orders(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    db: Session = Depends(get_db),
):
    # WHY: Admin tables must remain responsive under large datasets.
    total_count = db.query(func.count(NoteOrder.id)).scalar() or 0
    offset = (page - 1) * page_size
    orders = (
        db.query(NoteOrder)
        .options(joinedload(NoteOrder.user), joinedload(NoteOrder.note))
        .order_by(NoteOrder.created_at.desc())
        .offset(offset)
        .limit(page_size)
        .all()
    )

    return {
        "items": [
            {
                "id": o.id,
                "university_id": o.user.university_id if o.user else "",
                "user_name": o.user.name if o.user else "",
                "note_id": o.note_id,
                "subject": o.note.subject_name if o.note else "",
                "doctor": o.note.doctor_name if o.note else "",
                "price": o.note.price if o.note else "",
                "full_name": o.full_name,
                "phone": o.phone,
                "seat_number": o.seat_number,
                "created_at": o.created_at.strftime("%Y-%m-%d %H:%M"),
            }
            for o in orders
        ],
        "page": page,
        "page_size": page_size,
        "total_count": total_count,
    }
@app.delete("/admin/forum/comments/{comment_id}")
def admin_delete_comment(comment_id: int, db: Session = Depends(get_db)):
    c = db.query(ForumComment).filter(ForumComment.id == comment_id).first()
    if not c:
        raise HTTPException(status_code=404, detail="Comment not found")

    db.delete(c)
    db.commit()
    return {"message": "Comment deleted ✅"}
@app.delete("/admin/forum/sub/{sub_id}")
def delete_forum_sub(
    sub_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    sub = db.query(ForumSub).filter(ForumSub.id == sub_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Sub not found")

    # امسح كل البوستات التابعة ليه الأول
    db.query(ForumPost).filter(ForumPost.sub_id == sub_id).delete()
    db.query(ForumMember).filter(ForumMember.sub_id == sub_id).delete()

    db.delete(sub)
    db.commit()

    return {"message": "Sub deleted ✅"}
@app.delete("/notifications/{notification_id}")
def delete_notification(
    notification_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    n = db.query(Notification).filter(
        Notification.id == notification_id,
        Notification.user_id == user.id
    ).first()

    if not n:
        raise HTTPException(status_code=404, detail="Notification not found")

    db.delete(n)
    db.commit()

    return {"message": "Notification deleted ✅"}
@app.delete("/admin/study/subject/{subject_id}")
def delete_subject(
    subject_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin)
):
    subject = db.query(StudySubject).filter(StudySubject.id == subject_id).first()
    if not subject:
        raise HTTPException(status_code=404, detail="Subject not found")

    db.delete(subject)
    db.commit()
    return {"message": "Subject deleted"}


# ── Analytics (single-query, production-grade) ──
@app.get("/admin/dashboard/analytics")
def dashboard_analytics(
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    now = datetime.utcnow()
    today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    week_start = today_start - timedelta(days=now.weekday())
    month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    year_start = now.replace(month=1, day=1, hour=0, minute=0, second=0, microsecond=0)

    # ── Single query: daily breakdown last 30 days ──
    dialect = engine.dialect.name
    thirty_days_ago = today_start - timedelta(days=29)

    if dialect == "postgresql":
        daily_rows = db.execute(
            text("""
                SELECT
                    ua.created_at::date AS day,
                    ua.action,
                    COUNT(*) AS count,
                    COUNT(DISTINCT ua.user_id) AS unique_users
                FROM user_activities ua
                JOIN users u ON u.id = ua.user_id
                WHERE u.is_admin = FALSE AND ua.created_at >= :since
                GROUP BY ua.created_at::date, ua.action
                ORDER BY day ASC
            """),
            {"since": thirty_days_ago},
        ).mappings().all()
    else:
        daily_rows = db.execute(
            text("""
                SELECT
                    DATE(ua.created_at) AS day,
                    ua.action,
                    COUNT(*) AS count,
                    COUNT(DISTINCT ua.user_id) AS unique_users
                FROM user_activities ua
                JOIN users u ON u.id = ua.user_id
                WHERE u.is_admin = 0 AND ua.created_at >= :since
                GROUP BY DATE(ua.created_at), ua.action
                ORDER BY day ASC
            """),
            {"since": thirty_days_ago},
        ).mappings().all()

    # Build daily map
    daily_map = {}  # day -> {action -> {count, unique_users}}
    for row in daily_rows:
        day = str(row["day"])
        action = row["action"]
        if day not in daily_map:
            daily_map[day] = {}
        daily_map[day][action] = {"count": row["count"], "unique": row["unique_users"]}

    # ── Single query: hourly distribution today ──
    dialect = engine.dialect.name
    if dialect == "postgresql":
        hourly_rows = db.execute(
            text("""
                SELECT
                    EXTRACT(HOUR FROM ua.created_at)::int AS hour,
                    COUNT(*) AS count
                FROM user_activities ua JOIN users u ON u.id = ua.user_id
                WHERE u.is_admin = FALSE AND ua.created_at >= :today
                GROUP BY hour
                ORDER BY hour
            """),
            {"today": today_start},
        ).mappings().all()
    else:
        hourly_rows = db.execute(
            text("""
                SELECT
                    CAST(strftime('%H', ua.created_at) AS INTEGER) AS hour,
                    COUNT(*) AS count
                FROM user_activities ua JOIN users u ON u.id = ua.user_id
                WHERE u.is_admin = 0 AND ua.created_at >= :today
                GROUP BY hour
                ORDER BY hour
            """),
            {"today": today_start},
        ).mappings().all()
    hourly_dist = {str(r["hour"]).zfill(2): r["count"] for r in hourly_rows}

    # ── Today totals ──
    today_total = sum(r["count"] for r in hourly_rows)
    today_unique = db.execute(
        text("""
            SELECT COUNT(DISTINCT ua.user_id) AS c
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :today
        """),
        {"today": today_start},
    ).mappings().first()["c"] or 0

    # ── Single query: action breakdown ──
    action_rows = db.execute(
        text("""
            SELECT ua.action, COUNT(*) AS count, COUNT(DISTINCT ua.user_id) AS unique_users
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE
            GROUP BY ua.action
            ORDER BY count DESC
        """),
    ).mappings().all()
    action_breakdown = {}
    for r in action_rows:
        action_breakdown[r["action"]] = {"count": r["count"], "unique_users": r["unique_users"]}

    # ── DAU / WAU / MAU ──
    dau = today_unique
    wau = db.execute(
        text("""
            SELECT COUNT(DISTINCT ua.user_id) AS c
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :week
        """),
        {"week": week_start},
    ).mappings().first()["c"] or 0
    mau = db.execute(
        text("""
            SELECT COUNT(DISTINCT ua.user_id) AS c
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :month
        """),
        {"month": month_start},
    ).mappings().first()["c"] or 0
    yau = db.execute(
        text("""
            SELECT COUNT(DISTINCT ua.user_id) AS c
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :year
        """),
        {"year": year_start},
    ).mappings().first()["c"] or 0

    # ── Month-over-month growth ──
    prev_month_start = (month_start - timedelta(days=1)).replace(day=1)
    prev_mau = db.execute(
        text("""
            SELECT COUNT(DISTINCT ua.user_id) AS c
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :prev AND ua.created_at < :cur
        """),
        {"prev": prev_month_start, "cur": month_start},
    ).mappings().first()["c"] or 1
    growth_rate = round(((mau - prev_mau) / max(prev_mau, 1)) * 100, 1)

    # ── Study year breakdown ──
    year_dist_rows = db.execute(
        text("""
            SELECT u.study_year, COUNT(DISTINCT ua.user_id) AS users
            FROM user_activities ua
            JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :month
            GROUP BY u.study_year
            ORDER BY u.study_year
        """),
        {"month": month_start},
    ).mappings().all()
    year_dist = {str(r["study_year"] or 1): r["users"] for r in year_dist_rows}

    # ── Group breakdown ──
    group_dist_rows = db.execute(
        text("""
            SELECT u.study_group, COUNT(DISTINCT ua.user_id) AS users
            FROM user_activities ua
            JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE AND ua.created_at >= :month
            GROUP BY u.study_group
            ORDER BY u.study_group
        """),
        {"month": month_start},
    ).mappings().all()
    group_dist = {r["study_group"] or "A": r["users"] for r in group_dist_rows}

    # ── Total sessions all-time ──
    all_time_sessions = db.execute(
        text("""
            SELECT COUNT(*) AS c
            FROM user_activities ua JOIN users u ON u.id = ua.user_id
            WHERE u.is_admin = FALSE
        """),
    ).mappings().first()["c"] or 0

    # ── Week-over-week trend (last 4 weeks) ──
    week_trend = {}
    for i in range(3, -1, -1):
        ws = week_start - timedelta(weeks=i)
        we = ws + timedelta(days=7)
        val = db.execute(
            text("""
                SELECT COUNT(DISTINCT ua.user_id) AS c
                FROM user_activities ua JOIN users u ON u.id = ua.user_id
                WHERE u.is_admin = FALSE AND ua.created_at >= :ws AND ua.created_at < :we
            """),
            {"ws": ws, "we": we},
        ).mappings().first()["c"] or 0
        week_trend[ws.strftime("%m/%d")] = val

    return {
        "today": {
            "sessions": today_total,
            "unique_users": today_unique,
            "dau": dau,
        },
        "wau": wau,
        "mau": mau,
        "yau": yau,
        "growth_rate": growth_rate,
        "all_time_sessions": all_time_sessions,
        "daily_last_30_days": {day: sum(a.get("count", 0) for a in actions.values()) for day, actions in daily_map.items()},
        "daily_unique_last_30_days": {day: max((a.get("unique", 0) for a in actions.values()), default=0) for day, actions in daily_map.items()},
        "action_breakdown": action_breakdown,
        "hourly_distribution": hourly_dist,
        "week_trend": week_trend,
        "year_distribution": year_dist,
        "group_distribution": group_dist,
    }


setup_admin(app)
