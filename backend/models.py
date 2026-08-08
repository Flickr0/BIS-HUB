from sqlalchemy import (
    Column, Integer, String, Boolean, DateTime, ForeignKey, Text, Float, UniqueConstraint, BigInteger
)
from sqlalchemy.orm import relationship
from datetime import datetime
from database import Base
from pydantic import BaseModel, EmailStr, Field
from typing import Optional, Literal

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True)
    university_id = Column(String, unique=True, index=True)
    college = Column(String, nullable=False, default="bis_cairo_boys", index=True)
    name = Column(String)
    avatar = Column(String, default="male")
    email = Column(String, nullable=True, index=True)
    phone = Column(String, nullable=True, index=True)
    seat_number = Column(String, nullable=True)
    bio = Column(Text, nullable=True)
    whatsapp_link = Column(String, nullable=True)
    facebook_link = Column(String, nullable=True)
    instagram_link = Column(String, nullable=True)
    linkedin_link = Column(String, nullable=True)
    x_link = Column(String, nullable=True)
    hide_private_info = Column(Boolean, default=False, nullable=False)

    # 🆕 Study year (1-4) and study group (A-D)
    study_year = Column(Integer, nullable=True, default=1)
    study_group = Column(String, nullable=True, default="A")

    hashed_password = Column(String)
    is_admin = Column(Boolean, default=False)

# ====== PROFILE ======
class UpdateProfileRequest(BaseModel):
    full_name: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[EmailStr] = None
    study_year: Optional[int] = Field(default=None, ge=1, le=4)
    study_group: Optional[str] = Field(default=None, pattern=r"^[A-D]$")


# ====== FORGOT PASSWORD ======
class ForgotPasswordRequest(BaseModel):
    phone: str

class VerifyOtpRequest(BaseModel):
    phone: str
    code: str

class ResetPasswordRequest(BaseModel):
    reset_token: str
    new_password: str


# ====== SCHEDULE (optional request model) ======
class AddScheduleItemRequest(BaseModel):
    university_id: str
    college: str
    day: str
    subject: str
    start_time: str
    end_time: str
    place: Optional[str] = None
    type: Optional[str] = "lecture"
    study_year: Optional[int] = Field(default=1, ge=1, le=4)


# ---------- Study Files ----------
class StudySubject(Base):
    __tablename__ = "study_subjects"
    id = Column(Integer, primary_key=True, index=True)

    year = Column(Integer, nullable=False, index=True)  # 1..4
    term = Column(Integer, nullable=False, index=True)  # 1..2
    name = Column(String, nullable=False)

    files = relationship("StudyFile", back_populates="subject", cascade="all, delete-orphan")


class StudyFile(Base):
    __tablename__ = "study_files"
    id = Column(Integer, primary_key=True, index=True)

    subject_id = Column(Integer, ForeignKey("study_subjects.id"), nullable=False, index=True)
    title = Column(String, nullable=False)
    drive_url = Column(String, nullable=False)

    subject = relationship("StudySubject", back_populates="files")


# ---------- Notes ----------
class Note(Base):
    __tablename__ = "notes"
    id = Column(Integer, primary_key=True, index=True)

    subject_name = Column(String, nullable=False)
    doctor_name = Column(String, nullable=False)
    price = Column(Float, nullable=False)

    status = Column(String, default="available")  # available / sold_out
    created_at = Column(DateTime, default=datetime.utcnow, index=True)


class NoteOrder(Base):
    __tablename__ = "note_orders"
    id = Column(Integer, primary_key=True, index=True)

    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    note_id = Column(Integer, ForeignKey("notes.id"), nullable=False, index=True)

    full_name = Column(String, nullable=False)
    phone = Column(String, nullable=False)
    seat_number = Column(String, nullable=False)

    created_at = Column(DateTime, default=datetime.utcnow, index=True)

    user = relationship("User")
    note = relationship("Note")


# ---------- Forum ----------
class ForumSub(Base):
    __tablename__ = "forum_subs"
    id = Column(Integer, primary_key=True, index=True)

    subject_name = Column(String, unique=True, index=True, nullable=False)

    posts = relationship("ForumPost", back_populates="sub", cascade="all, delete-orphan")
    members = relationship("ForumMember", back_populates="sub", cascade="all, delete-orphan")


class ForumPost(Base):
    __tablename__ = "forum_posts"
    id = Column(Integer, primary_key=True, index=True)

    sub_id = Column(Integer, ForeignKey("forum_subs.id"), nullable=False, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)

    title = Column(String, nullable=False)
    body = Column(Text, nullable=False)

    upvotes = Column(Integer, default=0)

    created_at = Column(DateTime, default=datetime.utcnow, index=True)

    sub = relationship("ForumSub", back_populates="posts")
    user = relationship("User")

    comments = relationship("ForumComment", back_populates="post", cascade="all, delete-orphan")
    votes = relationship("ForumPostVote", back_populates="post", cascade="all, delete-orphan")


class ForumPostVote(Base):
    __tablename__ = "forum_post_votes"
    __table_args__ = (
        UniqueConstraint("post_id", "user_id", name="uq_forum_post_votes_post_user"),
    )

    id = Column(Integer, primary_key=True, index=True)
    post_id = Column(Integer, ForeignKey("forum_posts.id"), nullable=False, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    created_at = Column(DateTime, default=datetime.utcnow, index=True)

    post = relationship("ForumPost", back_populates="votes")
    user = relationship("User")


class ForumMember(Base):
    __tablename__ = "forum_members"
    __table_args__ = (
        UniqueConstraint("sub_id", "user_id", name="uq_forum_members_sub_user"),
    )

    id = Column(Integer, primary_key=True, index=True)
    sub_id = Column(Integer, ForeignKey("forum_subs.id"), nullable=False, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    is_sub_admin = Column(Boolean, nullable=False, default=False)
    joined_at = Column(DateTime, default=datetime.utcnow, index=True)

    sub = relationship("ForumSub", back_populates="members")
    user = relationship("User")


class ForumComment(Base):
    __tablename__ = "forum_comments"
    id = Column(Integer, primary_key=True, index=True)

    post_id = Column(Integer, ForeignKey("forum_posts.id"), nullable=False, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    parent_comment_id = Column(
        Integer,
        ForeignKey("forum_comments.id", ondelete="CASCADE"),
        nullable=True,
        index=True,
    )

    body = Column(Text, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, index=True)

    post = relationship("ForumPost", back_populates="comments")
    user = relationship("User")
    parent_comment = relationship(
        "ForumComment",
        remote_side=[id],
        backref="replies",
        passive_deletes=True,
    )



# ---------- Notifications (Inbox only) ----------
class Notification(Base):
    __tablename__ = "notifications"
    id = Column(Integer, primary_key=True, index=True)

    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)

    title = Column(String, nullable=False)
    message = Column(Text, nullable=False)

    is_read = Column(Boolean, default=False)
    type = Column(String, nullable=False, default="notification", index=True)
    status = Column(String, nullable=False, default="unread", index=True)
    expires_at = Column(DateTime, nullable=True, index=True)
    link_url = Column(Text, nullable=True)
    link_label = Column(String, nullable=True)

    created_at = Column(DateTime, default=datetime.utcnow, index=True)

    user = relationship("User")


# ---------- Announcements (Popup) ----------
class Announcement(Base):
    __tablename__ = "announcements"

    id = Column(BigInteger, primary_key=True, index=True, autoincrement=True)
    target_type = Column(String, nullable=False, index=True)  # all | user
    target_user_id = Column(Integer, ForeignKey("users.id"), nullable=True, index=True)

    title = Column(String, nullable=False)
    message = Column(Text, nullable=False)

    # Optional CTA link shown in popup.
    link_url = Column(Text, nullable=True)
    link_label = Column(String, nullable=True)

    starts_at = Column(DateTime, default=datetime.utcnow, index=True)
    ends_at = Column(DateTime, nullable=True, index=True)

    # Prepared for future use (stored, not used by logic yet).
    is_force = Column(Boolean, nullable=False, default=False)
    priority = Column(Integer, nullable=False, default=0)

    created_at = Column(DateTime, default=datetime.utcnow, index=True)
    created_by = Column(Integer, ForeignKey("users.id"), nullable=True, index=True)


class UserSeenAnnouncement(Base):
    __tablename__ = "user_seen_announcements"

    user_id = Column(Integer, ForeignKey("users.id"), primary_key=True)
    announcement_id = Column(BigInteger, ForeignKey("announcements.id"), primary_key=True)
    seen_at = Column(DateTime, default=datetime.utcnow, index=True)


class CreateAnnouncementRequest(BaseModel):
    target_type: Literal["all", "user"]
    target_username: Optional[str] = None
    title: str = Field(min_length=1, max_length=200)
    message: str = Field(min_length=1, max_length=4000)
    link_url: Optional[str] = Field(default=None, max_length=2000)
    link_label: Optional[str] = Field(default=None, max_length=60)
    starts_at: Optional[datetime] = None
    ends_at: Optional[datetime] = None

    # Prepared for future use (stored, not used by logic yet).
    is_force: Optional[bool] = None
    priority: Optional[int] = None


# ── Analytics (lightweight event tracking) ──
class UserActivity(Base):
    __tablename__ = "user_activities"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    action = Column(String, nullable=False, index=True)  # login, study_view, forum_view, notes_view
    created_at = Column(DateTime, default=datetime.utcnow, index=True)

    user = relationship("User")
