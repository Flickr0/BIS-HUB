"""
One-time database schema migration runner.

Run manually from the backend directory before starting the API:

    python run_migrations.py

This file is intentionally separate from FastAPI startup so web workers do not
run blocking DDL or fail health checks because of PostgreSQL statement_timeout.
"""

from __future__ import annotations

from sqlalchemy import inspect, text

from database import Base, engine
import models  # noqa: F401 - registers SQLAlchemy models with Base.metadata


PG_LOCK_TIMEOUT = "5s"
PG_STATEMENT_TIMEOUT = "120s"


def table_exists(conn, table_name: str) -> bool:
    return inspect(conn).has_table(table_name)


def column_exists(conn, table_name: str, column_name: str) -> bool:
    dialect = engine.dialect.name
    if dialect == "postgresql":
        row = conn.execute(
            text(
                """
                select 1
                from information_schema.columns
                where table_schema = current_schema()
                  and table_name = :table_name
                  and column_name = :column_name
                limit 1
                """
            ),
            {"table_name": table_name, "column_name": column_name},
        ).first()
        return row is not None

    if dialect == "sqlite":
        rows = conn.execute(text(f"PRAGMA table_info('{table_name}')")).fetchall()
        return column_name in {row[1] for row in rows}

    return column_name in {col["name"] for col in inspect(conn).get_columns(table_name)}


def set_migration_timeouts(conn) -> None:
    if engine.dialect.name != "postgresql":
        return
    conn.execute(text(f"set local lock_timeout = '{PG_LOCK_TIMEOUT}'"))
    conn.execute(text(f"set local statement_timeout = '{PG_STATEMENT_TIMEOUT}'"))


def add_column_if_missing(conn, table_name: str, column_name: str, ddl: str) -> None:
    if column_exists(conn, table_name, column_name):
        print(f"ok: {table_name}.{column_name} already exists")
        return
    print(f"migrate: adding {table_name}.{column_name}")
    conn.execute(text(ddl))


def create_index(conn, ddl: str) -> None:
    print(f"migrate: {ddl}")
    conn.execute(text(ddl))


def create_base_tables() -> None:
    print("migrate: creating missing base tables")
    Base.metadata.create_all(bind=engine)


def migrate_users(conn) -> None:
    dialect = engine.dialect.name
    if dialect == "postgresql":
        columns = {
            "bio": "ALTER TABLE users ADD COLUMN bio TEXT",
            "whatsapp_link": "ALTER TABLE users ADD COLUMN whatsapp_link TEXT",
            "facebook_link": "ALTER TABLE users ADD COLUMN facebook_link TEXT",
            "instagram_link": "ALTER TABLE users ADD COLUMN instagram_link TEXT",
            "linkedin_link": "ALTER TABLE users ADD COLUMN linkedin_link TEXT",
            "x_link": "ALTER TABLE users ADD COLUMN x_link TEXT",
            "hide_private_info": (
                "ALTER TABLE users ADD COLUMN hide_private_info BOOLEAN NOT NULL DEFAULT FALSE"
            ),
            "college": "ALTER TABLE users ADD COLUMN college TEXT",
        }
    else:
        columns = {
            "bio": "ALTER TABLE users ADD COLUMN bio TEXT",
            "whatsapp_link": "ALTER TABLE users ADD COLUMN whatsapp_link TEXT",
            "facebook_link": "ALTER TABLE users ADD COLUMN facebook_link TEXT",
            "instagram_link": "ALTER TABLE users ADD COLUMN instagram_link TEXT",
            "linkedin_link": "ALTER TABLE users ADD COLUMN linkedin_link TEXT",
            "x_link": "ALTER TABLE users ADD COLUMN x_link TEXT",
            "hide_private_info": (
                "ALTER TABLE users ADD COLUMN hide_private_info INTEGER NOT NULL DEFAULT 0"
            ),
            "college": "ALTER TABLE users ADD COLUMN college TEXT DEFAULT 'bis_cairo_boys'",
        }

    for column_name, ddl in columns.items():
        add_column_if_missing(conn, "users", column_name, ddl)

    conn.execute(
        text(
            """
            UPDATE users
            SET college = 'bis_cairo_boys'
            WHERE college IS NULL OR TRIM(college) = ''
            """
        )
    )

    # 🆕 study_year + study_group
    dialect = engine.dialect.name
    add_column_if_missing(
        conn,
        "users",
        "study_year",
        "ALTER TABLE users ADD COLUMN study_year INTEGER DEFAULT 1"
        if dialect == "postgresql"
        else "ALTER TABLE users ADD COLUMN study_year INTEGER DEFAULT 1",
    )
    add_column_if_missing(
        conn,
        "users",
        "study_group",
        "ALTER TABLE users ADD COLUMN study_group TEXT DEFAULT 'A'"
        if dialect == "postgresql"
        else "ALTER TABLE users ADD COLUMN study_group TEXT DEFAULT 'A'",
    )
    conn.execute(
        text(
            """
            UPDATE users
            SET study_year = 1
            WHERE study_year IS NULL
            """
        )
    )
    conn.execute(
        text(
            """
            UPDATE users
            SET study_group = 'A'
            WHERE study_group IS NULL OR TRIM(study_group) = ''
            """
        )
    )


def migrate_notifications(conn) -> None:
    dialect = engine.dialect.name
    expires_type = "TIMESTAMPTZ" if dialect == "postgresql" else "TIMESTAMP"
    add_column_if_missing(
        conn,
        "notifications",
        "type",
        "ALTER TABLE notifications ADD COLUMN type TEXT NOT NULL DEFAULT 'notification'",
    )
    add_column_if_missing(
        conn,
        "notifications",
        "status",
        "ALTER TABLE notifications ADD COLUMN status TEXT NOT NULL DEFAULT 'unread'",
    )
    add_column_if_missing(
        conn,
        "notifications",
        "expires_at",
        f"ALTER TABLE notifications ADD COLUMN expires_at {expires_type}",
    )
    add_column_if_missing(
        conn,
        "notifications",
        "link_url",
        "ALTER TABLE notifications ADD COLUMN link_url TEXT",
    )
    add_column_if_missing(
        conn,
        "notifications",
        "link_label",
        "ALTER TABLE notifications ADD COLUMN link_label TEXT",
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


def migrate_announcements(conn) -> None:
    add_column_if_missing(
        conn,
        "announcements",
        "link_url",
        "ALTER TABLE announcements ADD COLUMN link_url TEXT",
    )
    add_column_if_missing(
        conn,
        "announcements",
        "link_label",
        "ALTER TABLE announcements ADD COLUMN link_label TEXT",
    )


def migrate_forum_members(conn) -> None:
    dialect = engine.dialect.name
    ddl = (
        "ALTER TABLE forum_members ADD COLUMN is_sub_admin BOOLEAN NOT NULL DEFAULT FALSE"
        if dialect == "postgresql"
        else "ALTER TABLE forum_members ADD COLUMN is_sub_admin INTEGER NOT NULL DEFAULT 0"
    )
    add_column_if_missing(conn, "forum_members", "is_sub_admin", ddl)


def migrate_schedules(conn) -> None:
    dialect = engine.dialect.name
    ddl = (
        "ALTER TABLE schedules ADD COLUMN college TEXT"
        if dialect == "postgresql"
        else "ALTER TABLE schedules ADD COLUMN college TEXT DEFAULT 'bis_cairo_boys'"
    )
    add_column_if_missing(conn, "schedules", "college", ddl)
    conn.execute(
        text(
            """
            UPDATE schedules
            SET college = 'bis_cairo_boys'
            WHERE college IS NULL OR TRIM(college) = ''
            """
        )
    )

    # 🆕 study_year for schedules
    add_column_if_missing(
        conn,
        "schedules",
        "study_year",
        "ALTER TABLE schedules ADD COLUMN study_year INTEGER DEFAULT 1"
        if dialect == "postgresql"
        else "ALTER TABLE schedules ADD COLUMN study_year INTEGER DEFAULT 1",
    )
    conn.execute(
        text(
            """
            UPDATE schedules
            SET study_year = 1
            WHERE study_year IS NULL
            """
        )
    )


def migrate_schedule_group_settings(conn) -> None:
    if table_exists(conn, "schedule_group_settings"):
        print("ok: schedule_group_settings already exists")
        return

    if engine.dialect.name == "postgresql":
        conn.execute(
            text(
                """
                CREATE TABLE schedule_group_settings (
                    id SERIAL PRIMARY KEY,
                    college TEXT NOT NULL,
                    "group" TEXT NOT NULL,
                    is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
                    UNIQUE (college, "group")
                )
                """
            )
        )
    else:
        conn.execute(
            text(
                """
                CREATE TABLE schedule_group_settings (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    college TEXT NOT NULL,
                    "group" TEXT NOT NULL,
                    is_enabled INTEGER NOT NULL DEFAULT 0,
                    UNIQUE (college, "group")
                )
                """
            )
        )


def migrate_user_seen_announcements(conn) -> None:
    if table_exists(conn, "user_seen_announcements"):
        if engine.dialect.name != "postgresql":
            print("ok: user_seen_announcements already exists")
            return

        row = conn.execute(
            text(
                """
                select data_type, udt_name
                from information_schema.columns
                where table_schema = current_schema()
                  and table_name = 'user_seen_announcements'
                  and column_name = 'announcement_id'
                """
            )
        ).first()
        if row and row[0] != "uuid" and row[1] != "uuid":
            print("ok: user_seen_announcements already has compatible type")
            return

        print("migrate: recreating user_seen_announcements with BIGINT announcement_id")
        conn.execute(text("DROP TABLE user_seen_announcements CASCADE"))

    timestamp_type = (
        "TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW()"
        if engine.dialect.name == "postgresql"
        else "TIMESTAMP"
    )
    conn.execute(
        text(
            f"""
            CREATE TABLE user_seen_announcements (
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                announcement_id BIGINT NOT NULL REFERENCES announcements(id) ON DELETE CASCADE,
                seen_at {timestamp_type},
                PRIMARY KEY (user_id, announcement_id)
            )
            """
        )
    )


def migrate_indexes(conn) -> None:
    indexes = [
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
        "CREATE INDEX IF NOT EXISTS ix_user_seen_announcements_seen_at ON user_seen_announcements (seen_at)",
        "CREATE INDEX IF NOT EXISTS idx_user_activities_user_created_at ON user_activities (user_id, created_at)",
        "CREATE INDEX IF NOT EXISTS idx_user_activities_created_at ON user_activities (created_at)",
        "CREATE INDEX IF NOT EXISTS idx_user_activities_action ON user_activities (action)",
    ]
    for ddl in indexes:
        create_index(conn, ddl)


def run() -> None:
    create_base_tables()
    with engine.begin() as conn:
        set_migration_timeouts(conn)
        migrate_users(conn)
        migrate_notifications(conn)
        migrate_announcements(conn)
        migrate_forum_members(conn)
        migrate_schedules(conn)
        migrate_schedule_group_settings(conn)
        migrate_user_seen_announcements(conn)
        migrate_indexes(conn)
    print("migrate: done")


if __name__ == "__main__":
    run()
