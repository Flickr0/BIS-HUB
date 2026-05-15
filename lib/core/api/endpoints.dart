class Endpoints {
  static const String baseUrl = "https://flicker01-test-bis.hf.space";

  static const String hfRouterBaseUrl = "https://api.groq.com/openai/v1";
  static const String hfChatCompletions = "/chat/completions";
  static const String hfModel = "openai/gpt-oss-120b";
  static const String hfSystemPrompt =
      "أنت مساعد جامعي ذكي داخل تطبيق طلابي.\n"
      "لا تتعدي 200 توكن\n"
      "اشرح المفاهيم باللغة العربية البسيطة.\n"
      "اكتب الرد بصيغة Markdown مرتبة (عناوين + نقاط + ترقيم عند الحاجة).\n"
      "اجعل الرد مختصرًا افتراضيًا، ولا تدخل في تفاصيل كثيرة إلا إذا طلب المستخدم ذلك.";
  // Auth
  static const String register = "/auth/register";
  static const String login = "/auth/login";
  static const String me = "/auth/me";

  // Study
  static const String studySubjects = "/study/subjects";
  static const String studyFiles = "/study/files";

  // Notes
  static const String notesList = "/notes";
  static const String notesOrder = "/notes/order";

  // Forum
  static const String forumSubs = "/forum/subs";
  static const String forumPosts = "/forum/posts";
  static const String forumComments = "/forum/comments";
  static const String forumUpvote = "/forum/upvote";
  static const String forumJoin = "/forum/join";
  static const String forumLeave = "/forum/leave";
  static const String forumMembers = "/forum/members";
  static const String adminMakeAdmin = "/admin/users/make-admin";
  static const String adminRemoveAdmin = "/admin/users/remove-admin";

  // Notifications
  static const String notifications = "/notifications";
  static const String notificationsStream = "/notifications/stream";
  static const String notifRead = "/notifications/read";

  // Popup messages
  static const String popupMessages = "/popup-messages";
  static const String popupMessagesStream = "/popup-messages/stream";
}
