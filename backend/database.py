import os
import re
from urllib.parse import urlparse, parse_qsl, urlencode, urlunparse
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base

DATABASE_URL = os.getenv("DATABASE_URL", "")

if not DATABASE_URL:
    raise RuntimeError("DATABASE_URL is not set")


def _desired_sslmode(db_url: str) -> str:
    forced = os.getenv("PGSSLMODE")
    if forced:
        return forced

    safe_url = _sanitize_bracketed_host(db_url)

    try:
        host = urlparse(safe_url).hostname or ""
    except ValueError:
        host = ""

    if host in ("localhost", "127.0.0.1"):
        return "disable"

    if "supabase" in host:
        return "require"

    return "require"


def _sanitize_bracketed_host(db_url: str) -> str:
    match = re.search(r"@\[([^\]]+)\]", db_url)
    if not match:
        return db_url

    host = match.group(1)

    if ":" in host:
        return db_url

    return db_url.replace(f"@[{host}]", f"@{host}")


def _normalize_database_url(db_url: str) -> str:
    if db_url.startswith("sqlite"):
        return db_url

    safe_url = _sanitize_bracketed_host(db_url)

    try:
        parsed = urlparse(safe_url)
    except ValueError:
        return safe_url

    query = dict(parse_qsl(parsed.query, keep_blank_values=True))
    query["sslmode"] = _desired_sslmode(safe_url)

    return urlunparse(parsed._replace(query=urlencode(query)))


DATABASE_URL = _normalize_database_url(DATABASE_URL)


def _is_supabase_pooler(db_url: str) -> bool:
    safe_url = _sanitize_bracketed_host(db_url)

    try:
        host = urlparse(safe_url).hostname or ""
    except ValueError:
        host = ""

    return "pooler.supabase.com" in host


def _int_env(name: str, default: int) -> int:
    raw = os.getenv(name)

    if raw is None or raw.strip() == "":
        return default

    try:
        return int(raw)
    except ValueError:
        return default


def _postgres_connect_args(db_url: str) -> dict:
    args = {
        "connect_timeout": int(os.getenv("PGCONNECT_TIMEOUT", "10")),
    }

    args["sslmode"] = _desired_sslmode(db_url)

    return args


# -------------------------
# Engine configuration
# -------------------------

if DATABASE_URL.startswith("sqlite"):

    engine = create_engine(
        DATABASE_URL,
        connect_args={"check_same_thread": False},
        pool_pre_ping=True,
    )

else:
    # إعدادات آمنة لـ Supabase
    if _is_supabase_pooler(DATABASE_URL):
        default_pool_size = 5
        default_max_overflow = 5
    else:
        default_pool_size = 10
        default_max_overflow = 20

    engine = create_engine(
        DATABASE_URL,
        connect_args=_postgres_connect_args(DATABASE_URL),
        pool_size=_int_env("DB_POOL_SIZE", default_pool_size),
        max_overflow=_int_env("DB_MAX_OVERFLOW", default_max_overflow),
        pool_pre_ping=True,
        pool_recycle=1800,
        pool_timeout=30,
    )


# -------------------------
# Session
# -------------------------

SessionLocal = sessionmaker(
    autocommit=False,
    autoflush=False,
    bind=engine,
)


# -------------------------
# Base model
# -------------------------

Base = declarative_base()
