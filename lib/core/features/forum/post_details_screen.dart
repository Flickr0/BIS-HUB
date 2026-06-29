import "dart:async";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/user_avatar.dart";
import "package:bis_alazhar/core/features/forum/repositories/forum_post_details_cache_repository.dart";
import "package:bis_alazhar/core/features/profile/public_user_profile_screen.dart";
import "package:bis_alazhar/core/utils/input_validators.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "forum_api.dart";
import "../../api/endpoints.dart";

class PostDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> post;
  const PostDetailsScreen({super.key, required this.post});

  @override
  State<PostDetailsScreen> createState() => _PostDetailsScreenState();
}

class _PostDetailsScreenState extends State<PostDetailsScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _comments = [];
  bool _changed = false;
  late Map<String, dynamic> _postData;
  final _detailsCache = ForumPostDetailsCacheRepository();

  final _commentController = TextEditingController();
  final _commentFocusNode = FocusNode();

  bool _sending = false;
  late int votes;
  bool _isLiked = false;
  bool _voting = false;

  int? _replyToCommentId;
  String? _replyToName;
  final Map<int, int> _replyVisibleCounts = <int, int>{};

  String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return "م";
    final parts = trimmed.split(RegExp(r"\s+"));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    final first = parts.first.characters.first;
    final last = parts.last.characters.first;
    return (first + last).toUpperCase();
  }

  String? _resolveAvatar(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s == "male" || s == "female") return null;
    if (s.startsWith("http")) return s;
    return "${Endpoints.baseUrl}$s";
  }

  bool _toBool(dynamic raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw?.toString().trim().toLowerCase();
    return s == "1" || s == "true" || s == "yes";
  }

  Color _roleGlowColor({required bool isOwner, required bool isAdmin}) {
    if (isOwner) return const Color(0xFFFFCC57);
    if (isAdmin) return const Color(0xFF5CB8FF);
    return Colors.transparent;
  }

  Widget? _authorRoleBadge({required bool isOwner, required bool isAdmin}) {
    if (!isOwner && !isAdmin) return null;
    final icon = isOwner
        ? Icons.workspace_premium_rounded
        : Icons.verified_rounded;
    final colors = isOwner
        ? const [Color(0xFFFFF1A8), Color(0xFFFFB423)]
        : const [Color(0xFFA7DEFF), Color(0xFF54AFFF)];
    final iconColor = isOwner
        ? const Color(0xFF5A3B00)
        : const Color(0xFF0B2A4F);
    final borderColor = isOwner
        ? const Color(0xFF352300)
        : const Color(0xFF0A2A55);
    final glowColor = isOwner
        ? const Color(0xFFFFC64D)
        : const Color(0xFF5CB8FF);

    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: borderColor, width: 1.05),
        boxShadow: [
          BoxShadow(
            color: glowColor.withAlpha(125),
            blurRadius: 10,
            spreadRadius: 0.65,
          ),
        ],
      ),
      child: Icon(icon, size: 12, color: iconColor),
    );
  }

  int? _commentId(Map<String, dynamic> comment) {
    final id = comment["id"];
    if (id is num) return id.toInt();
    return int.tryParse(id?.toString() ?? "");
  }

  int? _parentCommentId(Map<String, dynamic> comment) {
    final raw =
        comment["parent_comment_id"] ??
        comment["parent_id"] ??
        comment["reply_to_id"];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? "");
  }

  bool _readLikedFlag(Map<String, dynamic> data) {
    final raw =
        data["is_liked"] ??
        data["is_upvoted"] ??
        data["liked"] ??
        data["upvoted"] ??
        data["liked_by_me"];
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw?.toString().trim().toLowerCase();
    return s == "1" || s == "true" || s == "yes";
  }

  String _formatRelative(dynamic rawDate) {
    final value = rawDate?.toString();
    if (value == null || value.trim().isEmpty) return "";

    final trimmed = value.trim();
    final hasTimezone = RegExp(r"(Z|[+-]\d{2}:\d{2})$").hasMatch(trimmed);

    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return "";

    // السيرفر بيرجع created_at بدون timezone في حالات كثيرة (UTC naive).
    // Dart يقرأه Local فيسبب فرق ساعتين تقريباً، فنعامله كـ UTC لو مفيش offset.
    final serverDateTime = hasTimezone
        ? parsed
        : DateTime.utc(
            parsed.year,
            parsed.month,
            parsed.day,
            parsed.hour,
            parsed.minute,
            parsed.second,
            parsed.millisecond,
            parsed.microsecond,
          );

    final now = DateTime.now();
    final local = serverDateTime.toLocal();
    final diff = now.difference(local);

    if (diff.isNegative) return "الآن";
    if (diff.inSeconds < 60) return "الآن";
    if (diff.inMinutes < 60) return "منذ ${diff.inMinutes} دقيقة";
    if (diff.inHours < 24) return "منذ ${diff.inHours} ساعة";
    if (diff.inDays < 30) return "منذ ${diff.inDays} يوم";

    return "${local.year}-${local.month.toString().padLeft(2, "0")}-${local.day.toString().padLeft(2, "0")}";
  }

  @override
  void initState() {
    super.initState();
    _postData = Map<String, dynamic>.from(widget.post);
    votes = (_postData["upvotes"] as num?)?.toInt() ?? 0;
    _isLiked = _readLikedFlag(_postData);
    _bootstrap();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final postId = (widget.post["id"] as num?)?.toInt();
    if (postId == null) {
      await _loadComments(showLoader: true);
      return;
    }

    try {
      final cached = await _detailsCache.getCached(postId: postId);
      if (cached != null && mounted) {
        setState(() {
          final merged = {..._postData, ...cached.post};
          final cachedVotes = (merged["upvotes"] as num?)?.toInt() ?? votes;
          _postData = {
            ...merged,
            "upvotes": cachedVotes,
            "comments_count": cached.comments.length,
          };
          _isLiked = _readLikedFlag(_postData);
          _comments = cached.comments;
          votes = cachedVotes;
          _loading = false;
          _error = null;
        });
        unawaited(_loadComments(showLoader: false));
        return;
      }
    } catch (_) {
      // ignore cache read errors
    }

    await _loadComments(showLoader: true);
  }

  List<Map<String, dynamic>> _commentsAsMaps() {
    return _comments
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }

  Future<void> _saveDetailsCache() async {
    final postId = (widget.post["id"] as num?)?.toInt();
    if (postId == null) return;
    try {
      await _detailsCache.save(
        postId: postId,
        post: _postData,
        comments: _commentsAsMaps(),
      );
    } catch (_) {
      // ignore cache write errors
    }
  }

  Future<void> _loadComments({bool showLoader = true}) async {
    if (showLoader) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      setState(() => _error = null);
    }

    try {
      final data = await ForumApi.getComments(postId: widget.post["id"]);
      final nextComments = data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      final hasChanges = _detailsCache.isDifferent(
        _commentsAsMaps(),
        nextComments,
      );
      if (!mounted) return;
      setState(() {
        _comments = nextComments;
        _replyVisibleCounts.clear();
        _postData = {
          ..._postData,
          "upvotes": votes,
          "comments_count": nextComments.length,
        };
        if (hasChanges) {
          _changed = true;
        }
      });
      unawaited(_saveDetailsCache());
    } on DioException catch (e) {
      final message =
          e.response?.data?["detail"]?.toString() ?? "فشل تحميل التعليقات";
      if (!mounted) return;
      if (showLoader) {
        setState(() => _error = message);
      }
    } catch (e) {
      if (!mounted) return;
      if (showLoader) {
        setState(() => _error = "Error: $e");
      }
    } finally {
      if (mounted && showLoader) {
        setState(() => _loading = false);
      }
    }
  }

  void _snack(String msg) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: colorScheme.surface,
      ),
    );
  }

  Future<void> _openUserProfile(
    int? userId, {
    Map<String, dynamic>? initialProfile,
  }) async {
    if (userId == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicUserProfileScreen(
          userId: userId,
          initialProfile: initialProfile,
        ),
      ),
    );
  }

  Map<String, dynamic> _result() {
    return {
      "id": (widget.post["id"] as num?)?.toInt(),
      "changed": _changed,
      "comments_count": _comments.length,
      "upvotes": votes,
      "is_liked": _isLiked,
    };
  }

  bool _canDeletePost() {
    final v =
        widget.post["can_delete"] ??
        widget.post["is_owner"] ??
        widget.post["is_mine"] ??
        widget.post["mine"];
    return v == true;
  }

  bool _canDeleteComment(Map<String, dynamic> comment) {
    final v =
        comment["can_delete"] ??
        comment["is_owner"] ??
        comment["is_mine"] ??
        comment["mine"];
    return v == true;
  }

  Future<void> _confirmDeletePost() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("حذف المنشور"),
        content: const Text("هل تريد حذف المنشور؟"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("إلغاء"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("حذف"),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _deletePost();
    }
  }

  Future<void> _deletePost() async {
    try {
      HapticFeedback.lightImpact();
      await ForumApi.deletePost(postId: widget.post["id"]);
      if (!mounted) return;
      Navigator.of(context).pop({"deleted": true});
    } catch (_) {
      _snack("تعذر حذف المنشور");
    }
  }

  Future<void> _confirmDeleteComment(int commentId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("حذف التعليق"),
        content: const Text(
          "هل تريد حذف التعليق؟ سيتم حذف كل الردود التابعة له.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("إلغاء"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("حذف"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      HapticFeedback.lightImpact();
      await ForumApi.deleteComment(commentId: commentId);
      _changed = true;
      await _loadComments(showLoader: false);
    } catch (_) {
      _snack("تعذر حذف التعليق");
    }
  }

  void _prepareReply({required int commentId, required String author}) {
    setState(() {
      _replyToCommentId = commentId;
      _replyToName = author;
    });
    _commentFocusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyToCommentId = null;
      _replyToName = null;
    });
  }

  Future<void> _sendComment() async {
    final body = _commentController.text.trim();
    final validation = InputValidators.commentBody(body);
    if (validation != null) {
      _snack(validation);
      return;
    }

    setState(() => _sending = true);
    try {
      HapticFeedback.lightImpact();
      await ForumApi.addComment(
        postId: widget.post["id"],
        body: body,
        parentCommentId: _replyToCommentId,
      );

      if (!mounted) return;
      _commentController.clear();
      _cancelReply();
      _changed = true;
      FocusScope.of(context).unfocus();
      await _loadComments(showLoader: false);
    } on DioException catch (e) {
      _snack(e.response?.data?["detail"]?.toString() ?? "فشل إرسال التعليق");
    } catch (e) {
      _snack("Error: $e");
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _upvote() async {
    if (_voting || _isLiked) return;
    setState(() => _voting = true);

    HapticFeedback.lightImpact();

    try {
      final res = await ForumApi.upvote(postId: widget.post["id"]);
      final serverVotes = (res["upvotes"] as num?)?.toInt();
      final message = (res["message"]?.toString() ?? "").toLowerCase();
      final alreadyLiked = message.contains("already");
      final nextLiked = true;

      setState(() {
        _isLiked = nextLiked;
        if (serverVotes != null) {
          votes = serverVotes;
        } else if (!alreadyLiked) {
          votes = votes + 1;
        }
        _changed = true;
        _postData = {..._postData, "upvotes": votes, "is_liked": _isLiked};
      });
      unawaited(_saveDetailsCache());
    } catch (_) {
      _snack("تعذر إضافة الإعجاب");
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  _CommentTree _buildCommentTree() {
    final all = <Map<String, dynamic>>[];
    final byId = <int, Map<String, dynamic>>{};

    for (final item in _comments) {
      if (item is! Map) continue;
      final comment = Map<String, dynamic>.from(item);
      all.add(comment);
      final id = _commentId(comment);
      if (id != null) {
        byId[id] = comment;
      }
    }

    final children = <int, List<Map<String, dynamic>>>{};
    final roots = <Map<String, dynamic>>[];

    for (final comment in all) {
      final parentId = _parentCommentId(comment);
      if (parentId != null && byId.containsKey(parentId)) {
        children
            .putIfAbsent(parentId, () => <Map<String, dynamic>>[])
            .add(comment);
      } else {
        roots.add(comment);
      }
    }

    return _CommentTree(roots: roots, children: children);
  }

  Widget _buildCommentItem({
    required Map<String, dynamic> comment,
    required Map<int, List<Map<String, dynamic>>> childrenByParent,
    required int depth,
    String? parentAuthorName,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    final commentId = _commentId(comment);
    final commentBody = comment["body"]?.toString() ?? "";
    final author = comment["author_name"]?.toString() ?? "طالب";
    final authorId =
        (comment["author_id"] as num?)?.toInt() ??
        (comment["user_id"] as num?)?.toInt();
    final avatar = _resolveAvatar(comment["author_avatar"]);
    final createdAt = _formatRelative(comment["created_at"]);
    final canDelete = commentId != null && _canDeleteComment(comment);
    final hasParent = _parentCommentId(comment) != null;
    final replyTargetName =
        (comment["parent_author_name"] ??
                comment["reply_to_name"] ??
                parentAuthorName)
            ?.toString()
            .trim();

    final replies = commentId == null
        ? const <Map<String, dynamic>>[]
        : (childrenByParent[commentId] ?? const <Map<String, dynamic>>[]);
    final totalReplies = replies.length;
    final visibleRepliesCount = totalReplies == 0 || commentId == null
        ? 0
        : (_replyVisibleCounts[commentId] ?? 1).clamp(1, totalReplies);
    final visibleReplies = totalReplies == 0
        ? const <Map<String, dynamic>>[]
        : replies.take(visibleRepliesCount).toList();

    return Padding(
      padding: EdgeInsetsDirectional.only(start: depth * context.rs(18.0)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.all(context.rs(12)),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(context.rs(16)),
              border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 20 : 12)),
              boxShadow: isDark ? [] : [
                BoxShadow(
                  color: Colors.black.withAlpha(8),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: () => _openUserProfile(authorId),
                      borderRadius: BorderRadius.circular(999),
                      child: UserAvatar(
                        imageUrl: avatar,
                        size: context.rs(34),
                        initials: _initials(author),
                        backgroundColor: colorScheme.primary.withAlpha(40),
                        initialsColor: colorScheme.primary,
                        iconSize: context.rs(14),
                      ),
                    ),
                    SizedBox(width: context.rs(10)),
                    Expanded(
                      child: InkWell(
                        onTap: () => _openUserProfile(authorId),
                        borderRadius: BorderRadius.circular(context.rs(8)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              author,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                                fontSize: context.sp(14, min: 12, max: 16),
                              ),
                            ),
                            if (createdAt.isNotEmpty)
                              Text(
                                createdAt,
                                style: TextStyle(
                                  color: colorScheme.onSurface.withAlpha(150),
                                  fontSize: context.sp(12, min: 10, max: 14),
                                ),
                              ),
                            if (hasParent &&
                                replyTargetName != null &&
                                replyTargetName.isNotEmpty)
                              Text(
                                "ردًا على $replyTargetName",
                                style: TextStyle(
                                  color: colorScheme.primary.withAlpha(220),
                                  fontSize: context.sp(12, min: 10, max: 14),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (canDelete)
                      IconButton(
                        onPressed: () => _confirmDeleteComment(commentId),
                        icon: Icon(Icons.delete_outline_rounded, size: context.rs(22)),
                        color: colorScheme.onSurface.withAlpha(150),
                        splashRadius: context.rs(20),
                        tooltip: "حذف",
                      ),
                  ],
                ),
                SizedBox(height: context.rs(8)),
                Text(
                  commentBody,
                  style: TextStyle(
                    color: colorScheme.onSurface.withAlpha(220),
                    fontSize: context.sp(15, min: 13, max: 17),
                    height: 1.55,
                  ),
                ),
                SizedBox(height: context.rs(10)),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: commentId == null
                        ? null
                        : () => _prepareReply(
                            commentId: commentId,
                            author: author,
                          ),
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.onSurface.withAlpha(180),
                      padding: EdgeInsets.symmetric(
                        horizontal: context.rs(8),
                        vertical: 0,
                      ),
                      minimumSize: Size(0, context.rs(32)),
                    ),
                    icon: Icon(Icons.reply_rounded, size: context.rs(18)),
                    label: Text(
                      "رد",
                      style: TextStyle(fontSize: context.sp(14, min: 12, max: 16)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (totalReplies > visibleRepliesCount) ...[
            SizedBox(height: context.rs(6)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  if (commentId == null || totalReplies == 0) return;
                  setState(() {
                    final current = _replyVisibleCounts[commentId] ?? 1;
                    final next = current + 4;
                    _replyVisibleCounts[commentId] = next > totalReplies
                        ? totalReplies
                        : next;
                  });
                },
                icon: Icon(Icons.keyboard_arrow_down_rounded, size: context.rs(18)),
                label: Text(
                  "عرض المزيد (${totalReplies - visibleRepliesCount})",
                  style: TextStyle(fontSize: context.sp(14, min: 12, max: 16)),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurface.withAlpha(180),
                  minimumSize: Size(0, context.rs(30)),
                  padding: EdgeInsets.symmetric(horizontal: context.rs(8)),
                ),
              ),
            ),
          ],
          if (visibleReplies.isNotEmpty) ...[
            SizedBox(height: context.rs(6)),
            ...visibleReplies.map(
              (reply) => Padding(
                padding: EdgeInsets.only(bottom: context.rs(10)),
                child: _buildCommentItem(
                  comment: reply,
                  childrenByParent: childrenByParent,
                  depth: depth + 1,
                  parentAuthorName: author,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPostCard() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final body = _postData["body"]?.toString() ?? "";
    final author = _postData["author_name"]?.toString() ?? "طالب";
    final authorId =
        (_postData["author_id"] as num?)?.toInt() ??
        (_postData["user_id"] as num?)?.toInt();
    final authorAvatar = _resolveAvatar(_postData["author_avatar"]);
    final authorIsOwner = _toBool(_postData["author_is_owner"]);
    final authorIsAdmin =
        !authorIsOwner &&
        (_toBool(_postData["author_is_admin"]) ||
            _toBool(_postData["author_is_sub_admin"]));
    final roleBadge = _authorRoleBadge(
      isOwner: authorIsOwner,
      isAdmin: authorIsAdmin,
    );
    final roleGlow = _roleGlowColor(
      isOwner: authorIsOwner,
      isAdmin: authorIsAdmin,
    );
    final createdAt = _formatRelative(_postData["created_at"]);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.rs(18)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(26)),
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 20 : 12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 45 : 15),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _openUserProfile(
                    authorId,
                    initialProfile: {
                      "full_name": author,
                      "avatar":
                          _postData["author_avatar"] ?? _postData["avatar"],
                      "is_owner": _postData["author_is_owner"],
                      "is_admin": _postData["author_is_admin"],
                      "is_sub_admin": _postData["author_is_sub_admin"],
                    },
                  ),
                  borderRadius: BorderRadius.circular(context.rs(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        author,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: context.sp(20, min: 18, max: 24),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: context.rs(2)),
                      Text(
                        createdAt.isEmpty ? "الآن" : createdAt,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: colorScheme.onSurface.withAlpha(150),
                          fontSize: context.sp(11, min: 9, max: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: context.rs(12)),
              InkWell(
                onTap: () => _openUserProfile(
                  authorId,
                  initialProfile: {
                    "full_name": author,
                    "avatar": _postData["author_avatar"] ?? _postData["avatar"],
                    "is_owner": _postData["author_is_owner"],
                    "is_admin": _postData["author_is_admin"],
                    "is_sub_admin": _postData["author_is_sub_admin"],
                  },
                ),
                borderRadius: BorderRadius.circular(999),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: roleBadge == null
                            ? null
                            : [
                                BoxShadow(
                                  color: roleGlow.withAlpha(isDark ? 145 : 80),
                                  blurRadius: context.rs(14),
                                  spreadRadius: context.rs(2),
                                ),
                              ],
                      ),
                      child: UserAvatar(
                        imageUrl: authorAvatar,
                        size: context.rs(48),
                        initials: _initials(author),
                        backgroundColor: colorScheme.primary.withAlpha(40),
                        initialsColor: colorScheme.primary,
                        borderWidth: roleBadge == null ? context.rs(2) : context.rs(2.2),
                        borderColor: roleBadge == null
                            ? colorScheme.onSurface.withAlpha(24)
                            : roleGlow.withAlpha(190),
                      ),
                    ),
                    if (roleBadge != null)
                      Positioned(right: -context.rs(5), top: -context.rs(8), child: roleBadge),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: context.rs(26)),
          Text(
            body,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: context.sp(20, min: 18, max: 24),
              fontWeight: FontWeight.w500,
              height: 1.65,
            ),
          ),
          SizedBox(height: context.rs(20)),
          Divider(color: colorScheme.onSurface.withAlpha(24), height: 1),
          SizedBox(height: context.rs(12)),
          Row(
            textDirection: TextDirection.rtl,
            children: [
              GestureDetector(
                onTap: _upvote,
                child: Row(
                  children: [
                    Icon(
                      _isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _isLiked
                          ? const Color(0xFFFF5D73)
                          : colorScheme.onSurface.withAlpha(150),
                      size: context.rs(24),
                    ),
                    SizedBox(width: context.rs(6)),
                    Text(
                      "$votes",
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: context.sp(18, min: 16, max: 22),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.rs(16)),
              Row(
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: colorScheme.onSurface.withAlpha(150),
                    size: context.rs(24),
                  ),
                  SizedBox(width: context.rs(6)),
                  Text(
                    "${_comments.length}",
                    style: TextStyle(
                      color: colorScheme.onSurface, 
                      fontSize: context.sp(17, min: 15, max: 20)
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCommentsSection() {
    final colorScheme = Theme.of(context).colorScheme;
    final content = <Widget>[_buildPostCard(), SizedBox(height: context.rs(14))];

    if (_loading) {
      content.add(
        Padding(
          padding: EdgeInsets.symmetric(vertical: context.rs(24)),
          child: Center(child: CircularProgressIndicator(color: colorScheme.primary)),
        ),
      );
      return ListView(
        padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(12)),
        children: content,
      );
    }

    if (_error != null) {
      content.add(
        Padding(
          padding: EdgeInsets.all(context.rs(16)),
          child: Column(
            children: [
              Icon(
                Icons.cloud_off,
                size: context.rs(40),
                color: colorScheme.onSurface.withAlpha(179),
              ),
              SizedBox(height: context.rs(10)),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(204),
                  fontSize: context.sp(14, min: 12, max: 16),
                ),
              ),
              SizedBox(height: context.rs(10)),
              ElevatedButton(
                onPressed: _loadComments,
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
      return ListView(
        padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(12)),
        children: content,
      );
    }

    final tree = _buildCommentTree();

    content.add(
      Row(
        children: [
          Text(
            "التعليقات",
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: context.sp(24, min: 20, max: 28),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(width: context.rs(8)),
          Container(
            padding: EdgeInsets.symmetric(horizontal: context.rs(10), vertical: context.rs(4)),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(context.rs(20)),
              border: Border.all(color: colorScheme.onSurface.withAlpha(20)),
            ),
            child: Text(
              "${_comments.length}",
              style: TextStyle(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    content.add(SizedBox(height: context.rs(12)));

    if (tree.roots.isEmpty) {
      content.add(
        Padding(
          padding: EdgeInsets.symmetric(vertical: context.rs(24), horizontal: context.rs(8)),
          child: Text(
            "لا توجد تعليقات حتى الآن. كن أول من يعلق!",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface.withAlpha(179),
              fontSize: context.sp(14, min: 12, max: 16),
            ),
          ),
        ),
      );
    } else {
      content.addAll(
        tree.roots.map(
          (comment) => Padding(
            padding: EdgeInsets.only(bottom: context.rs(12)),
            child: _buildCommentItem(
              comment: comment,
              childrenByParent: tree.children,
              depth: 0,
              parentAuthorName: null,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(12)),
      children: content,
    );
  }

  Widget _buildComposer() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.fromLTRB(context.rs(12), context.rs(10), context.rs(12), context.rs(12)),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.onSurface.withAlpha(20))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyToCommentId != null)
            Container(
              margin: EdgeInsets.only(bottom: context.rs(8)),
              padding: EdgeInsets.symmetric(horizontal: context.rs(12), vertical: context.rs(8)),
              decoration: BoxDecoration(
                color: colorScheme.primary.withAlpha(isDark ? 40 : 20),
                borderRadius: BorderRadius.circular(context.rs(12)),
                border: Border.all(color: colorScheme.primary.withAlpha(isDark ? 80 : 40)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      "الرد على: ${_replyToName ?? "تعليق"}",
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: context.sp(14, min: 12, max: 16),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _cancelReply,
                    icon: Icon(
                      Icons.close_rounded,
                      color: colorScheme.onSurface.withAlpha(150),
                      size: context.rs(22),
                    ),
                    splashRadius: context.rs(18),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  focusNode: _commentFocusNode,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: context.sp(15, min: 13, max: 17),
                  ),
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1500,
                  decoration: InputDecoration(
                    hintText: _replyToCommentId == null
                        ? "اكتب تعليقاً..."
                        : "اكتب ردك...",
                    hintStyle: TextStyle(
                      color: colorScheme.onSurface.withAlpha(120),
                      fontSize: context.sp(15, min: 13, max: 17),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(context.rs(16)),
                      borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(context.rs(16)),
                      borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: context.rs(16),
                      vertical: context.rs(10),
                    ),
                    filled: true,
                    fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
                    counterText: "",
                  ),
                ),
              ),
              SizedBox(width: context.rs(10)),
              IconButton.filled(
                onPressed: _sending ? null : _sendComment,
                icon: _sending
                    ? SizedBox(
                        width: context.rs(20),
                        height: context.rs(20),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : Icon(Icons.send_rounded, size: context.rs(24), color: colorScheme.onPrimary),
                style: IconButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  padding: EdgeInsets.all(context.rs(12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        Navigator.of(context).pop(_result());
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text("تفاصيل المنشور"),
          actions: [
            if (_canDeletePost())
              IconButton(
                tooltip: "حذف المنشور",
                onPressed: _confirmDeletePost,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: Stack(
          children: [
            const AuroraBackground(),
            SafeArea(
              child: Column(
                children: [
                  SizedBox(height: context.rs(12)),
                  Expanded(child: _buildCommentsSection()),
                  _buildComposer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentTree {
  final List<Map<String, dynamic>> roots;
  final Map<int, List<Map<String, dynamic>>> children;

  const _CommentTree({required this.roots, required this.children});
}
