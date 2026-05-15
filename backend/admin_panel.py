from sqladmin import Admin, ModelView
from models import (
    User, StudySubject, StudyFile,
    Note, NoteOrder,
    ForumSub, ForumPost, ForumComment,
    Notification
)
from database import engine

# Admin Views
class UserAdmin(ModelView, model=User):
    column_list = [User.id, User.university_id, User.name, User.avatar, User.is_admin]
    column_searchable_list = [User.university_id, User.name]
    name_plural = "Users"


class StudySubjectAdmin(ModelView, model=StudySubject):
    column_list = [StudySubject.id, StudySubject.year, StudySubject.term, StudySubject.name]
    name_plural = "Study Subjects"


class StudyFileAdmin(ModelView, model=StudyFile):
    column_list = [StudyFile.id, StudyFile.subject_id, StudyFile.title, StudyFile.drive_url]
    name_plural = "Study Files"


class NoteAdmin(ModelView, model=Note):
    column_list = [Note.id, Note.subject_name, Note.doctor_name, Note.price, Note.status, Note.created_at]
    name_plural = "Notes"


class NoteOrderAdmin(ModelView, model=NoteOrder):
    column_list = [NoteOrder.id, NoteOrder.note_id, NoteOrder.user_id, NoteOrder.full_name, NoteOrder.phone, NoteOrder.seat_number, NoteOrder.created_at]
    name_plural = "Note Orders"


class ForumSubAdmin(ModelView, model=ForumSub):
    column_list = [ForumSub.id, ForumSub.subject_name]
    name_plural = "Forum Subs"


class ForumPostAdmin(ModelView, model=ForumPost):
    column_list = [ForumPost.id, ForumPost.sub_id, ForumPost.user_id, ForumPost.title, ForumPost.upvotes, ForumPost.created_at]
    column_searchable_list = [ForumPost.title, ForumPost.body]
    name_plural = "Forum Posts"


class ForumCommentAdmin(ModelView, model=ForumComment):
    column_list = [ForumComment.id, ForumComment.post_id, ForumComment.user_id, ForumComment.created_at]
    column_searchable_list = [ForumComment.body]
    name_plural = "Forum Comments"


class NotificationAdmin(ModelView, model=Notification):
    column_list = [Notification.id, Notification.user_id, Notification.title, Notification.is_read, Notification.created_at]
    column_searchable_list = [Notification.title, Notification.message]
    name_plural = "Notifications"


def setup_admin(app):
    admin = Admin(app, engine)
    admin.add_view(UserAdmin)
    admin.add_view(StudySubjectAdmin)
    admin.add_view(StudyFileAdmin)
    admin.add_view(NoteAdmin)
    admin.add_view(NoteOrderAdmin)
    admin.add_view(ForumSubAdmin)
    admin.add_view(ForumPostAdmin)
    admin.add_view(ForumCommentAdmin)
    admin.add_view(NotificationAdmin)
