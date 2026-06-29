import "dart:async";

import "package:bis_alazhar/app/widgets/forum_group_decorator.dart";
import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/home_list_items.dart";
import "package:bis_alazhar/app/widgets/user_avatar.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "../../api/endpoints.dart";
import "../auth/auth_api.dart";
import "../profile/public_user_profile_screen.dart";
import "forum_api.dart";
import "repositories/forum_posts_repository_impl.dart";
import "post_details_screen.dart";
import "create_post_screen.dart";

class ForumPostsScreen extends StatefulWidget {
  final int subId;
  final String subName;
  final Map<String, dynamic>? sub;

  const ForumPostsScreen({
    super.key,
    required this.subId,
    required this.subName,
    this.sub,
  });

  @override
  State<ForumPostsScreen> createState() => _ForumPostsScreenState();
}

class _ForumPostsScreenState extends State<ForumPostsScreen>
    with TickerProviderStateMixin {
  final ForumPostsRepositoryImpl _postsRepository = ForumPostsRepositoryImpl();
  bool _loading = true;
  String? _error;
  List<dynamic> _posts = [];
  List<dynamic> _myPosts = [];
  final _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _memberQueryDebounce;
  String _q = "";
  String _myQ = "";
  String _memberQuery = "";
  int _membersRevision = 0;
  int _lastMembersFilterRevision = -1;
  String _lastMembersFilterQuery = "";
  List<Map<String, dynamic>> _lastMembersFilterResult = const [];
  int _page = 1;
  final int _pageSize = 20;
  bool _hasMore = true;
  bool _loadingMore = false;
  int _myPage = 1;
  bool _myHasMore = true;
  bool _myLoadingMore = false;
  bool _myLoading = false;
  String? _myError;
  bool _myLoaded = false;
  bool _showHeader = true;
  int _selectedTab = 1;
  bool _isMember = false;
  int _members = 0;
  bool _joining = false;
  bool _membersLoading = false;
  String? _membersError;
  List<Map<String, dynamic>> _membersList = [];
  bool _viewerIsOwner = false;
  bool _viewerCanKick = false;
  bool? _viewerRoleLoaded = false;
  bool _viewerRoleLoading = false;
  final Set<int> _adminRoleLoadingIds = <int>{};
  final Set<int> _kickingMemberIds = <int>{};
  final Set<int> _upvotingPostIds = <int>{};
  static const List<String> _kTabs = [
    "عن النادي",
    "المنشورات",
    "الأعضاء",
    "منشوراتي",
  ];

  @override
  void initState() {
    super.initState();
    final sub = widget.sub ?? const <String, dynamic>{};
    _isMember = sub["is_member"] == true;
    _viewerIsOwner = false;
    _viewerCanKick =
        sub["can_kick_members"] == true ||
        sub["is_sub_admin"] == true ||
        sub["is_admin"] == true;
    _members = _readInt(sub, const [
      "members",
      "members_count",
      "member_count",
    ], 0);
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _memberQueryDebounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _setMemberQueryNow(String raw) {
    final next = raw.trim();
    if (next == _memberQuery) return;
    setState(() => _memberQuery = next);
  }

  void _onMemberQueryChanged(String raw) {
    if (_selectedTab != 2) return;
    final next = raw.trim();
    if (next == _memberQuery) return;
    _memberQueryDebounce?.cancel();
    _memberQueryDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      _setMemberQueryNow(next);
    });
  }

  List<Map<String, dynamic>> _filteredMembersList() {
    final query = _memberQuery.trim().toLowerCase();
    if (_lastMembersFilterRevision == _membersRevision &&
        _lastMembersFilterQuery == query) {
      return _lastMembersFilterResult;
    }

    final filtered = query.isEmpty
        ? _membersList
        : _membersList
              .where((m) {
                final name = (m["name"] ?? "").toString().toLowerCase();
                final uni = (m["university_id"] ?? "").toString().toLowerCase();
                return name.contains(query) || uni.contains(query);
              })
              .toList(growable: false);

    _lastMembersFilterRevision = _membersRevision;
    _lastMembersFilterQuery = query;
    _lastMembersFilterResult = filtered;
    return filtered;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final shouldShow = position.pixels <= 12;
    if (shouldShow != _showHeader) {
      setState(() => _showHeader = shouldShow);
    }
    if (position.pixels >= position.maxScrollExtent - 200) {
      if (_selectedTab == 1) {
        _loadMore();
      } else if (_selectedTab == 3) {
        _loadMoreMy();
      }
    }
  }

  Future<void> _load({String? q, bool reset = true}) async {
    if (q != null) _q = q;
    if (reset) {
      _page = 1;
      _hasMore = true;
      _loadingMore = false;
    }

    final canUseCache = reset && _q.trim().isEmpty;
    var hasCached = false;

    if (canUseCache) {
      try {
        final cached = await _postsRepository.getCachedFirstPage(
          subId: widget.subId,
        );
        if (cached != null && mounted) {
          final cachedPosts = cached.items.map((e) => e.toJson()).toList();
          setState(() {
            _posts = cachedPosts;
            _page = 1;
            _hasMore = cachedPosts.length == _pageSize;
            _loading = false;
            _error = null;
          });
          hasCached = true;
          _fillMissingCommentCounts();
        }
      } catch (_) {}
    }

    if (reset && !hasCached) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      List<Map<String, dynamic>> networkData;
      if (canUseCache) {
        final sync = await _postsRepository.syncFirstPage(
          subId: widget.subId,
          q: _q,
          pageSize: _pageSize,
        );
        networkData = sync.items.map((e) => e.toJson()).toList();
      } else {
        networkData = await _postsRepository.fetchPostsPage(
          subId: widget.subId,
          q: _q,
          page: 1,
          pageSize: _pageSize,
          mine: false,
        );
      }
      final likedById = <int, bool>{
        ..._collectLikedFlags(_posts),
        ..._collectLikedFlags(_myPosts),
      };
      _applyLikedFlagsToPosts(networkData, likedById);

      if (!mounted) return;
      final merged = _mergePostsUnique(primary: networkData, secondary: _posts);
      setState(() {
        _posts = merged;
        _page = 1;
        _hasMore = networkData.length == _pageSize;
        _error = null;
      });
      if (canUseCache) {
        unawaited(_persistFirstPageCache());
      }
      _fillMissingCommentCounts();
    } on DioException catch (e) {
      if (!mounted) return;
      if (_posts.isEmpty) {
        setState(
          () => _error =
              e.response?.data?["detail"]?.toString() ?? "شل تحميل البوستات",
        );
      }
    } catch (e) {
      if (!mounted) return;
      if (_posts.isEmpty) {
        setState(() => _error = "Error: $e");
      }
    } finally {
      if (mounted && reset) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final data = await _postsRepository.fetchPostsPage(
        subId: widget.subId,
        q: _q,
        page: nextPage,
        pageSize: _pageSize,
        mine: false,
      );
      if (!mounted) return;
      final merged = _mergePostsUnique(primary: _posts, secondary: data);
      setState(() {
        _page = nextPage;
        _posts = merged;
        _hasMore = data.length == _pageSize;
      });
      if (_q.trim().isEmpty) {
        unawaited(_persistFirstPageCache());
      }
      _fillMissingCommentCounts();
    } catch (_) {
      // keep silent to avoid interrupting scroll
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  List<dynamic> _mergePostsUnique({
    required List<dynamic> primary,
    required List<dynamic> secondary,
  }) {
    final out = <dynamic>[];
    final seenIds = <int>{};
    final seenFallback = <String>{};
    final secondaryById = <int, Map<String, dynamic>>{};

    for (final item in secondary) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map["id"] as num?)?.toInt();
      if (id == null) continue;
      secondaryById[id] = map;
    }

    void appendUnique(List<dynamic> source, {bool fromPrimary = false}) {
      for (final item in source) {
        if (item is! Map) {
          out.add(item);
          continue;
        }
        final map = Map<String, dynamic>.from(item);
        final id = (map["id"] as num?)?.toInt();
        if (id != null) {
          if (fromPrimary) {
            final fallback = secondaryById[id];
            if (!_hasLikedField(map) && fallback != null) {
              final liked = _readLikedField(fallback);
              if (liked != null) {
                map["is_liked"] = liked;
              }
            }
          }
          if (seenIds.contains(id)) continue;
          seenIds.add(id);
          out.add(map);
          continue;
        }
        final fallback =
            "${map["title"] ?? ""}|${map["created_at"] ?? ""}|${map["user_id"] ?? ""}";
        if (seenFallback.contains(fallback)) continue;
        seenFallback.add(fallback);
        out.add(map);
      }
    }

    appendUnique(primary, fromPrimary: true);
    appendUnique(secondary);
    return out;
  }

  bool _hasLikedField(Map<String, dynamic> map) {
    return map.containsKey("is_liked") ||
        map.containsKey("is_upvoted") ||
        map.containsKey("liked") ||
        map.containsKey("upvoted") ||
        map.containsKey("liked_by_me");
  }

  bool? _readLikedField(Map<String, dynamic> map) {
    final raw =
        map["is_liked"] ??
        map["is_upvoted"] ??
        map["liked"] ??
        map["upvoted"] ??
        map["liked_by_me"];
    if (raw == null) return null;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    if (s == "1" || s == "true" || s == "yes") return true;
    if (s == "0" || s == "false" || s == "no") return false;
    return null;
  }

  Map<int, bool> _collectLikedFlags(List<dynamic> source) {
    final out = <int, bool>{};
    for (final item in source) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map["id"] as num?)?.toInt();
      if (id == null) continue;
      final liked = _readLikedField(map);
      if (liked == null) continue;
      out[id] = liked;
    }
    return out;
  }

  void _applyLikedFlagsToPosts(
    List<Map<String, dynamic>> target,
    Map<int, bool> likedById,
  ) {
    for (final post in target) {
      final id = (post["id"] as num?)?.toInt();
      if (id == null) continue;
      if (_hasLikedField(post)) continue;
      final liked = likedById[id];
      if (liked == null) continue;
      post["is_liked"] = liked;
    }
  }

  void _applyPostPatchById({
    required int postId,
    required Map<String, dynamic> patch,
    bool remove = false,
  }) {
    void applyTo(List<dynamic> list) {
      final index = list.indexWhere(
        (item) => item is Map && (item["id"] as num?)?.toInt() == postId,
      );
      if (index == -1) return;
      if (remove) {
        list.removeAt(index);
        return;
      }
      final current = Map<String, dynamic>.from(list[index] as Map);
      current.addAll(patch);
      list[index] = current;
    }

    applyTo(_posts);
    applyTo(_myPosts);
  }

  Map<String, dynamic>? _findPostById(int postId) {
    for (final item in _posts) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map["id"] as num?)?.toInt();
      if (id == postId) return map;
    }
    for (final item in _myPosts) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map["id"] as num?)?.toInt();
      if (id == postId) return map;
    }
    return null;
  }

  Future<void> _upvotePostFromFeed(int postId) async {
    if (_upvotingPostIds.contains(postId)) return;

    final current = _findPostById(postId);
    if (current == null) return;

    final alreadyLiked = _readLikedField(current) == true;
    if (alreadyLiked) return;

    final oldVotes = _readInt(current, const ["upvotes"], 0);

    setState(() {
      _upvotingPostIds.add(postId);
      _applyPostPatchById(
        postId: postId,
        patch: {"is_liked": true, "upvotes": oldVotes + 1},
      );
    });
    unawaited(_persistFirstPageCache());

    try {
      final res = await ForumApi.upvote(postId: postId);
      if (!mounted) return;

      final serverVotes = (res["upvotes"] as num?)?.toInt();
      final patch = <String, dynamic>{"is_liked": true};
      if (serverVotes != null) {
        patch["upvotes"] = serverVotes;
      }

      setState(() {
        _applyPostPatchById(postId: postId, patch: patch);
      });
      unawaited(_persistFirstPageCache());
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _applyPostPatchById(
          postId: postId,
          patch: {"is_liked": false, "upvotes": oldVotes},
        );
      });
      final msg =
          e.response?.data?["detail"]?.toString() ?? "تعذر إضافة الإعجاب";
      _snack(msg);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _applyPostPatchById(
          postId: postId,
          patch: {"is_liked": false, "upvotes": oldVotes},
        );
      });
      _snack("تعذر إضافة الإعجاب");
    } finally {
      if (mounted) {
        setState(() => _upvotingPostIds.remove(postId));
      }
    }
  }

  Future<void> _persistFirstPageCache() async {
    final query = _q.trim();
    if (query.isNotEmpty) return;
    final posts = _posts
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    await _postsRepository.saveFirstPage(
      subId: widget.subId,
      posts: posts,
      pageSize: _pageSize,
    );
  }

  Future<void> _loadMy({String? q, bool reset = true}) async {
    if (reset) {
      setState(() {
        _myLoading = true;
        _myError = null;
        if (q != null) _myQ = q;
        _myPage = 1;
        _myHasMore = true;
        _myLoadingMore = false;
      });
    } else {
      if (q != null) _myQ = q;
    }
    try {
      final data = await _postsRepository.fetchPostsPage(
        subId: widget.subId,
        q: _myQ,
        page: 1,
        pageSize: _pageSize,
        mine: true,
      );
      final likedById = <int, bool>{
        ..._collectLikedFlags(_myPosts),
        ..._collectLikedFlags(_posts),
      };
      _applyLikedFlagsToPosts(data, likedById);
      if (!mounted) return;
      setState(() {
        _myPosts = data;
        _myPage = 1;
        _myHasMore = data.length == _pageSize;
        _myLoaded = true;
      });
      _fillMissingCommentCountsForMy();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _myError =
            e.response?.data?["detail"]?.toString() ?? "شل تحميل منشوراتي";
        _myLoaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _myError = "Error: $e";
        _myLoaded = true;
      });
    } finally {
      if (mounted && reset) setState(() => _myLoading = false);
    }
  }

  Future<void> _loadMoreMy() async {
    if (_myLoadingMore || _myLoading || !_myHasMore) return;
    setState(() => _myLoadingMore = true);
    try {
      final nextPage = _myPage + 1;
      final data = await _postsRepository.fetchPostsPage(
        subId: widget.subId,
        q: _myQ,
        page: nextPage,
        pageSize: _pageSize,
        mine: true,
      );
      final likedById = <int, bool>{
        ..._collectLikedFlags(_myPosts),
        ..._collectLikedFlags(_posts),
      };
      _applyLikedFlagsToPosts(data, likedById);
      if (!mounted) return;
      setState(() {
        _myPage = nextPage;
        _myPosts.addAll(data);
        _myHasMore = data.length == _pageSize;
      });
      _fillMissingCommentCountsForMy();
    } catch (_) {
      // keep silent to avoid interrupting scroll
    } finally {
      if (mounted) setState(() => _myLoadingMore = false);
    }
  }

  Future<void> _fillMissingCommentCounts() async {
    final posts = _posts
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    for (final p in posts) {
      final id = (p["id"] as num?)?.toInt();
      if (id == null) continue;
      if (p["comments_count"] != null) continue;
      try {
        final comments = await ForumApi.getComments(postId: id);
        if (!mounted) return;
        final index = _posts.indexWhere(
          (item) => item is Map && (item["id"] as num?)?.toInt() == id,
        );
        if (index == -1) continue;
        final updated = Map<String, dynamic>.from(_posts[index] as Map);
        updated["comments_count"] = comments.length;
        setState(() => _posts[index] = updated);
      } catch (_) {
        // ignore failures to keep UI responsive
      }
    }
  }

  Future<void> _fillMissingCommentCountsForMy() async {
    final posts = _myPosts
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    for (final p in posts) {
      final id = (p["id"] as num?)?.toInt();
      if (id == null) continue;
      if (p["comments_count"] != null) continue;
      try {
        final comments = await ForumApi.getComments(postId: id);
        if (!mounted) return;
        final index = _myPosts.indexWhere(
          (item) => item is Map && (item["id"] as num?)?.toInt() == id,
        );
        if (index == -1) continue;
        final updated = Map<String, dynamic>.from(_myPosts[index] as Map);
        updated["comments_count"] = comments.length;
        setState(() => _myPosts[index] = updated);
      } catch (_) {
        // ignore failures to keep UI responsive
      }
    }
  }

  String _initialsFromName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return "؟";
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

  Color _memberRoleGlowColor({required bool isOwner, required bool isAdmin}) {
    if (isOwner) return const Color(0xFFFFCC57);
    if (isAdmin) return const Color(0xFF5CB8FF);
    return Colors.transparent;
  }

  Widget? _memberRoleBadge({required bool isOwner, required bool isAdmin}) {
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
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: glowColor.withAlpha(120),
            blurRadius: 9,
            spreadRadius: 0.55,
          ),
        ],
      ),
      child: Icon(icon, size: 10.5, color: iconColor),
    );
  }

  Future<void> _loadMembers({bool force = false}) async {
    if (_membersLoading) return;
    if (!force && _membersList.isNotEmpty) return;
    setState(() {
      _membersLoading = true;
      _membersError = null;
    });
    try {
      final data = await ForumApi.getMembers(subId: widget.subId);
      final list = data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _membersList = list;
        _membersRevision += 1;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(
        () => _membersError =
            e.response?.data?["detail"]?.toString() ?? "شل تحميل الأعضاء",
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _membersError = "Error: $e");
    } finally {
      if (mounted) setState(() => _membersLoading = false);
    }
  }

  Future<void> _loadViewerRole() async {
    if (_viewerRoleLoaded == true || _viewerRoleLoading) return;
    _viewerRoleLoading = true;
    final sub = widget.sub ?? const <String, dynamic>{};
    final subCanKick =
        sub["can_kick_members"] == true ||
        sub["is_sub_admin"] == true ||
        sub["is_admin"] == true;
    if (!mounted) {
      _viewerRoleLoading = false;
      return;
    }
    setState(() {
      // Never trust owner state from sub payload.
      _viewerIsOwner = false;
      _viewerCanKick = subCanKick;
      _viewerRoleLoaded = false;
    });
    try {
      final me = await AuthApi.me();
      if (!mounted) return;
      final isOwner = me["is_owner"] == true;
      final isAdmin = me["is_admin"] == true;
      setState(() {
        // authoritative permissions from logged-in user.
        _viewerIsOwner = isOwner;
        _viewerCanKick = isOwner || isAdmin || subCanKick;
        _viewerRoleLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _viewerIsOwner = false;
        _viewerCanKick = subCanKick;
        _viewerRoleLoaded = true;
      });
    } finally {
      _viewerRoleLoading = false;
    }
  }

  Future<void> _setMemberAdmin({
    required int userId,
    required bool makeAdmin,
  }) async {
    if (_adminRoleLoadingIds.contains(userId)) return;
    setState(() => _adminRoleLoadingIds.add(userId));
    try {
      if (makeAdmin) {
        await ForumApi.assignGroupAdmin(
          subId: widget.subId,
          targetUserId: userId,
        );
      } else {
        await ForumApi.revokeGroupAdmin(
          subId: widget.subId,
          targetUserId: userId,
        );
      }
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _membersList.length; i++) {
          final memberUserId = (_membersList[i]["user_id"] as num?)?.toInt();
          if (memberUserId == userId) {
            _membersList[i]["is_sub_admin"] = makeAdmin;
            break;
          }
        }
      });
      _snack(
        makeAdmin
            ? "تم تعيين العضو كأدمن لهذا الجروب"
            : "تمت إزالة أدمن الجروب",
      );
    } on DioException catch (e) {
      final msg =
          e.response?.data?["detail"]?.toString() ?? "تعذر تحديث صلاحية الأدمن";
      _snack(msg);
    } catch (_) {
      _snack("تعذر تحديث صلاحية الأدمن");
    } finally {
      if (mounted) setState(() => _adminRoleLoadingIds.remove(userId));
    }
  }

  Future<void> _kickMember({
    required int userId,
    required String displayName,
  }) async {
    if (_kickingMemberIds.contains(userId)) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("طرد عضو"),
        content: Text(
          "هل تريد طرد ${displayName.trim().isEmpty ? "هذا العضو" : displayName} من الجروب؟",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("إلغاء"),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("طرد"),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _kickingMemberIds.add(userId));
    try {
      final res = await ForumApi.kickMember(
        subId: widget.subId,
        targetUserId: userId,
      );
      if (!mounted) return;
      final serverMembers = res["members"];
      setState(() {
        _membersList.removeWhere(
          (m) => (m["user_id"] as num?)?.toInt() == userId,
        );
        _membersRevision += 1;
        if (serverMembers is num) {
          _members = serverMembers.toInt();
        } else {
          _members = (_members - 1).clamp(0, 1 << 30);
        }
      });
      _snack("تم طرد العضو من الجروب");
    } on DioException catch (e) {
      final msg = e.response?.data?["detail"]?.toString() ?? "تعذر طرد العضو";
      _snack(msg);
    } catch (_) {
      _snack("تعذر طرد العضو");
    } finally {
      if (mounted) setState(() => _kickingMemberIds.remove(userId));
    }
  }

  void _snack(String msg) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: colorScheme.onPrimary)),
        backgroundColor: colorScheme.primary,
      ),
    );
  }

  bool _isNullOrBlank(dynamic value) {
    if (value == null) return true;
    if (value is String) return value.trim().isEmpty;
    return false;
  }

  Map<String, dynamic> _normalizeProfileSeed(Map<String, dynamic> source) {
    final mapped = <String, dynamic>{
      "full_name":
          source["full_name"] ?? source["name"] ?? source["author_name"],
      "avatar": source["avatar"] ?? source["author_avatar"],
      "university_id":
          source["university_id"] ??
          source["author_university_id"] ??
          source["user_university_id"],
      "is_owner": source["is_owner"] ?? source["author_is_owner"],
      "is_admin": source["is_admin"] ?? source["author_is_admin"],
      "is_sub_admin": source["is_sub_admin"] ?? source["author_is_sub_admin"],
    };
    mapped.removeWhere((_, v) => _isNullOrBlank(v));
    return mapped;
  }

  Map<String, dynamic>? _memberProfileSeedFromCache(int userId) {
    for (final member in _membersList) {
      final id = (member["user_id"] as num?)?.toInt();
      if (id != userId) continue;
      return _normalizeProfileSeed(member);
    }
    return null;
  }

  Future<Map<String, dynamic>?> _fetchMemberProfileSeed(int userId) async {
    try {
      final members = await ForumApi.getMembers(subId: widget.subId);
      final normalized = members
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) {
        setState(() {
          _membersList = normalized;
          _membersRevision += 1;
        });
      }
      for (final member in normalized) {
        final id = (member["user_id"] as num?)?.toInt();
        if (id == userId) {
          return _normalizeProfileSeed(member);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _openUserProfileById(
    int? userId, {
    Map<String, dynamic>? initialProfile,
  }) async {
    if (userId == null) return;

    final seed = <String, dynamic>{};
    if (initialProfile != null) {
      seed.addAll(_normalizeProfileSeed(initialProfile));
    }

    var memberSeed = _memberProfileSeedFromCache(userId);
    memberSeed ??= await _fetchMemberProfileSeed(userId);
    if (memberSeed != null) {
      for (final entry in memberSeed.entries) {
        final existing = seed[entry.key];
        if (_isNullOrBlank(existing)) {
          seed[entry.key] = entry.value;
        }
      }
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicUserProfileScreen(
          userId: userId,
          initialProfile: seed.isEmpty ? null : seed,
        ),
      ),
    );
  }

  Future<void> _toggleMembership() async {
    if (_joining) return;
    setState(() => _joining = true);
    try {
      if (_isMember) {
        final res = await ForumApi.leaveSub(subId: widget.subId);
        final members = res["members"];
        setState(() {
          _isMember = false;
          if (members is num) {
            _members = members.toInt();
          } else {
            _members = (_members - 1).clamp(0, 1 << 30);
          }
        });
      } else {
        final res = await ForumApi.joinSub(subId: widget.subId);
        final members = res["members"];
        setState(() {
          _isMember = true;
          if (members is num) {
            _members = members.toInt();
          } else {
            _members = _members + 1;
          }
        });
      }
      if (mounted && (_selectedTab == 2 || _membersList.isNotEmpty)) {
        _loadMembers(force: true);
      }
    } catch (e) {
      _snack("تعذر تحديث العضوية");
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Map<String, dynamic> _result() {
    return {
      "sub_id": widget.subId,
      "is_member": _isMember,
      "members_count": _members,
    };
  }

  String _readString(
    Map<String, dynamic> map,
    List<String> keys,
    String fallback,
  ) {
    for (final key in keys) {
      final v = map[key];
      if (v != null && v.toString().trim().isNotEmpty)
        return v.toString().trim();
    }
    return fallback;
  }

  int _readInt(Map<String, dynamic> map, List<String> keys, int fallback) {
    for (final key in keys) {
      final v = map[key];
      if (v is num) return v.toInt();
      if (v is String) {
        final parsed = int.tryParse(v);
        if (parsed != null) return parsed;
      }
    }
    return fallback;
  }

  int _myPostsCountForHeader(Map<String, dynamic> sub) {
    final fromSub = _readInt(sub, const [
      "my_posts",
      "my_posts_count",
      "my_posts_total",
    ], -1);
    if (fromSub >= 0) return fromSub;
    if (_myLoaded) return _myPosts.length;
    return 0;
  }

  Color _colorForName(String name) {
    const colors = [
      Color(0xFF1FB6FF),
      Color(0xFF2ED8B6),
      Color(0xFFFF8A3D),
      Color(0xFF8A5CFF),
      Color(0xFFFFC857),
    ];
    return colors[name.hashCode.abs() % colors.length];
  }

  IconData _iconForName(String name, String category) {
    final text = name.toLowerCase();
    if (text.contains("هندسة")) return Icons.architecture_rounded;
    if (text.contains("تصوير")) return Icons.photo_camera_rounded;
    if (text.contains("رياض")) return Icons.sports_soccer_rounded;
    if (text.contains("مذاكرة")) return Icons.menu_book_rounded;
    if (category.contains("الهندسة")) return Icons.architecture_rounded;
    if (category.contains("الفنون")) return Icons.brush_rounded;
    if (category.contains("الرياضة")) return Icons.sports_basketball_rounded;
    return Icons.groups_2_rounded;
  }

  bool _canDeletePost(Map<String, dynamic> post) {
    final v =
        post["can_delete"] ??
        post["is_owner"] ??
        post["is_mine"] ??
        post["mine"];
    if (v == true) return true;
    return false;
  }

  Future<void> _deletePost(int index, int postId) async {
    try {
      HapticFeedback.lightImpact();
      await ForumApi.deletePost(postId: postId);
      if (!mounted) return;
      setState(() {
        if (index >= 0 && index < _posts.length) {
          _posts.removeAt(index);
        }
      });
      unawaited(_persistFirstPageCache());
    } catch (_) {
      _snack("تعذر حذف المنشور");
    }
  }

  Future<void> _deleteMyPost(int index, int postId) async {
    try {
      HapticFeedback.lightImpact();
      await ForumApi.deletePost(postId: postId);
      if (!mounted) return;
      setState(() {
        if (index >= 0 && index < _myPosts.length) {
          _myPosts.removeAt(index);
        }
      });
    } catch (_) {
      _snack("تعذر حذف المنشور");
    }
  }

  Widget _buildTabs() {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: context.rs(42),
      child: ListView.separated(
        padding: EdgeInsets.symmetric(horizontal: context.rs(16)),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, i) {
          final selected = i == _selectedTab;
          return InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              setState(() {
                _selectedTab = i;
                if (i == 1) {
                  _searchController.text = _q;
                } else if (i == 2) {
                  _searchController.text = _memberQuery;
                } else if (i == 3) {
                  _searchController.text = _myQ;
                } else {
                  _searchController.clear();
                }
              });
              if (i == 2) {
                _loadMembers();
                _loadViewerRole();
              }
              if (i == 3 && !_myLoaded) _loadMy(q: _myQ, reset: true);
            },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: context.rs(14), vertical: context.rs(8)),
              decoration: BoxDecoration(
                color: selected
                    ? colorScheme.primary
                    : colorScheme.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurface.withAlpha(20),
                ),
              ),
              child: Text(
                _kTabs[i],
                style: TextStyle(
                  color: selected 
                      ? colorScheme.onPrimary 
                      : colorScheme.onSurface.withAlpha(220),
                  fontWeight: FontWeight.w700,
                  fontSize: context.sp(14, min: 12, max: 16),
                ),
              ),
            ),
          );
        },
        separatorBuilder: (_, __) => SizedBox(width: context.rs(8)),
        itemCount: _kTabs.length,
      ),
    );
  }

  Widget _buildPlaceholderTab(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withAlpha(190)),
        ),
      ),
    );
  }

  Widget _buildMembersContent() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    if (_membersLoading) {
      return Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    }
    if (_membersError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.group_off,
                size: 56,
                color: colorScheme.onSurface.withAlpha(179),
              ),
              const SizedBox(height: 10),
              Text(
                _membersError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurface.withAlpha(200)),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => _loadMembers(force: true),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    }
    final query = _memberQuery.trim().toLowerCase();
    final filtered = _filteredMembersList();

    Widget? manageHeader;
    if (_viewerRoleLoaded == true && _viewerIsOwner) {
      manageHeader = Container(
        margin: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(10)),
        padding: EdgeInsets.symmetric(horizontal: context.rs(12), vertical: context.rs(10)),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(context.rs(14)),
          border: Border.all(color: colorScheme.onSurface.withAlpha(24)),
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Container(
              width: context.rs(30),
              height: context.rs(30),
              decoration: BoxDecoration(
                color: colorScheme.primary.withAlpha(45),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                Icons.admin_panel_settings_outlined,
                color: colorScheme.primary,
                size: context.rs(18),
              ),
            ),
            SizedBox(width: context.rs(10)),
            Expanded(
              child: Text(
                "إدارة الجروب: تعيين/إزالة أدمن + طرد أي عضو من هذا الجروب.",
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(225),
                  fontWeight: FontWeight.w600,
                  fontSize: context.sp(12, min: 10, max: 14),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (filtered.isEmpty) {
      return Column(
        children: [
          if (manageHeader != null) manageHeader,
          Expanded(
            child: _buildPlaceholderTab(
              query.isEmpty
                  ? "لا يوجد أعضاء حتى الآن."
                  : "لا يوجد أعضاء مطابقون للبحث.",
            ),
          ),
        ],
      );
    }

    final membersList = ListView.separated(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(16)),
      itemCount: filtered.length,
      separatorBuilder: (_, __) => SizedBox(height: context.rs(10)),
      itemBuilder: (context, i) {
        final m = filtered[i];
        final userId = (m["user_id"] as num?)?.toInt();
        final name = (m["name"] ?? "").toString();
        final uni = (m["university_id"] ?? "").toString();
        final isMe = m["is_me"] == true;
        final isSubAdmin = m["is_sub_admin"] == true;
        final isSystemAdmin = m["is_admin"] == true;
        final isOwner = m["is_owner"] == true;
        final isUpdating =
            userId != null && _adminRoleLoadingIds.contains(userId);
        final isKicking = userId != null && _kickingMemberIds.contains(userId);
        final canManageAdmin =
            _viewerRoleLoaded == true &&
            _viewerIsOwner &&
            userId != null &&
            !isOwner &&
            !isMe;
        final canKickMember =
            _viewerCanKick && userId != null && !isMe && !isOwner;
        final initials = _initialsFromName(name.isNotEmpty ? name : "مستخدم");
        final color = _colorForName(name.isNotEmpty ? name : "user");
        final avatarUrl = _resolveAvatar(m["avatar"]);
        final memberIsAdmin = !isOwner && (isSubAdmin || isSystemAdmin);
        final roleGlow = _memberRoleGlowColor(
          isOwner: isOwner,
          isAdmin: memberIsAdmin,
        );
        final roleBadge = _memberRoleBadge(
          isOwner: isOwner,
          isAdmin: memberIsAdmin,
        );
        return HomeSurfaceCard(
          padding: EdgeInsets.symmetric(horizontal: context.rs(16), vertical: context.rs(12)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(context.rs(12)),
                    onTap: userId == null
                        ? null
                        : () => _openUserProfileById(userId),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: context.rs(2)),
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: roleBadge == null
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: roleGlow.withAlpha(isDark ? 140 : 60),
                                            blurRadius: context.rs(12),
                                            spreadRadius: context.rs(1.5),
                                          ),
                                        ],
                                ),
                                child: UserAvatar(
                                  imageUrl: avatarUrl,
                                  size: context.rs(44),
                                  initials: initials,
                                  backgroundColor: color.withAlpha(isDark ? 220 : 180),
                                  initialsColor: Colors.white,
                                  iconSize: context.rs(18),
                                  borderWidth: roleBadge == null ? 0 : context.rs(1.8),
                                  borderColor: roleBadge == null
                                      ? Colors.transparent
                                      : roleGlow.withAlpha(190),
                                ),
                              ),
                              if (roleBadge != null)
                                Positioned(
                                  right: -context.rs(3),
                                  top: -context.rs(6),
                                  child: roleBadge,
                                ),
                            ],
                          ),
                          SizedBox(width: context.rs(12)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name.isEmpty ? "مستخدم" : name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: colorScheme.onSurface,
                                          fontWeight: FontWeight.w700,
                                          fontSize: context.sp(14, min: 12, max: 16),
                                        ),
                                      ),
                                    ),
                                    if (isOwner)
                                      Container(
                                        margin: EdgeInsets.only(right: context.rs(8)),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: context.rs(8),
                                          vertical: context.rs(4),
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFFFFC857,
                                          ).withAlpha(isDark ? 210 : 180),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          "مالك التطبيق",
                                          style: TextStyle(
                                            color: Colors.black,
                                            fontSize: context.sp(10, min: 9, max: 12),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    if (isSubAdmin)
                                      Container(
                                        margin: EdgeInsets.only(right: context.rs(8)),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: context.rs(8),
                                          vertical: context.rs(4),
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme.primary.withAlpha(isDark ? 190 : 160),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          "أدمن الجروب",
                                          style: TextStyle(
                                            color: isDark ? Colors.black : Colors.white,
                                            fontSize: context.sp(10, min: 9, max: 12),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    if (!isSubAdmin && isSystemAdmin)
                                      Container(
                                        margin: EdgeInsets.only(right: context.rs(8)),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: context.rs(8),
                                          vertical: context.rs(4),
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF4A90E2,
                                          ).withAlpha(isDark ? 185 : 160),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          "أدمن النظام",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: context.sp(10, min: 9, max: 12),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    if (isMe)
                                      Container(
                                        margin: EdgeInsets.only(right: context.rs(8)),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: context.rs(8),
                                          vertical: context.rs(4),
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme.primary.withAlpha(isDark ? 200 : 170),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          "أنت",
                                          style: TextStyle(
                                            color: isDark ? Colors.black : Colors.white,
                                            fontSize: context.sp(11, min: 10, max: 13),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (uni.isNotEmpty)
                                  Padding(
                                    padding: EdgeInsets.only(top: context.rs(4)),
                                    child: Text(
                                      uni,
                                      style: TextStyle(
                                        color: colorScheme.onSurface.withAlpha(180),
                                        fontSize: context.sp(12, min: 10, max: 14),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (canManageAdmin || canKickMember)
                  Padding(
                    padding: EdgeInsets.only(right: context.rs(10)),
                    child: SizedBox(
                      width: context.rs(118),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (canManageAdmin)
                            SizedBox(
                              height: context.rs(34),
                              child: FilledButton(
                                onPressed: isUpdating
                                    ? null
                                    : () => _setMemberAdmin(
                                        userId: userId,
                                        makeAdmin: !isSubAdmin,
                                      ),
                                style: FilledButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: context.rs(10),
                                  ),
                                  backgroundColor: isSubAdmin
                                      ? const Color(0xFF843B62)
                                      : colorScheme.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: isUpdating
                                    ? SizedBox(
                                        width: context.rs(14),
                                        height: context.rs(14),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colorScheme.onPrimary,
                                        ),
                                      )
                                    : Text(
                                        isSubAdmin
                                            ? "إزالة أدمن"
                                            : "تعيين أدمن",
                                        style: TextStyle(
                                          fontSize: context.sp(10, min: 9, max: 12),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          if (canManageAdmin && canKickMember)
                            SizedBox(height: context.rs(8)),
                          if (canKickMember)
                            SizedBox(
                              height: context.rs(34),
                              child: OutlinedButton(
                                onPressed: isKicking
                                    ? null
                                    : () => _kickMember(
                                        userId: userId,
                                        displayName: name,
                                      ),
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: context.rs(10),
                                  ),
                                  foregroundColor: const Color(0xFFFF8A80),
                                  side: const BorderSide(
                                    color: Color(0xFFFF8A80),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: isKicking
                                    ? SizedBox(
                                        width: context.rs(13),
                                        height: context.rs(13),
                                        child: const CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFFFF8A80),
                                        ),
                                      )
                                    : Text(
                                        "طرد من الجروب",
                                        style: TextStyle(
                                          fontSize: context.sp(10, min: 9, max: 12),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    return Column(
      children: [
        if (manageHeader != null) manageHeader,
        Expanded(child: membersList),
      ],
    );
  }

  Widget _buildStatsBar({
    required int members,
    required int posts,
    required int myPosts,
    required Color accent,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    Widget statItem(String label, String value) {
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: context.sp(22, min: 18, max: 26),
                height: 1,
              ),
            ),
            SizedBox(height: context.rs(4)),
            Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurface.withAlpha(170),
                fontSize: context.sp(12, min: 10, max: 14),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    Widget divider() {
      return Container(width: 1, height: context.rs(32), color: colorScheme.onSurface.withAlpha(22));
    }

    return Container(
      height: context.rs(78),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xCC050A14) : colorScheme.surface.withAlpha(200),
        borderRadius: BorderRadius.circular(context.rs(16)),
        border: Border.all(color: colorScheme.onSurface.withAlpha(14)),
        boxShadow: [
          BoxShadow(
            color: accent.withAlpha(isDark ? 18 : 10),
            blurRadius: context.rs(18),
            offset: Offset(0, context.rs(8)),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.rs(10)),
        child: Row(
          children: [
            statItem("عضو", "$members"),
            divider(),
            statItem("منشور", "$posts"),
            divider(),
            statItem("منشوراتي", "$myPosts"),
          ],
        ),
      ),
    );
  }

  Widget _buildPostsContent({
    required List<dynamic> posts,
    required bool loading,
    required String? error,
    required bool loadingMore,
    required Future<void> Function() onRefresh,
    required VoidCallback onRetry,
    required String emptyText,
    required void Function(int index, Map<String, dynamic> update) onUpdate,
    required bool Function(Map<String, dynamic> post) canDelete,
    required Future<void> Function(int index, int postId) onDelete,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    if (loading) {
      return Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    }
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off,
                size: 56,
                color: colorScheme.onSurface.withAlpha(179),
              ),
              const SizedBox(height: 10),
              Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(204),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.onSurface,
                  side: BorderSide(color: colorScheme.onSurface.withAlpha(128)),
                ),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    }
    if (posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.comment_outlined,
              size: 60,
              color: colorScheme.onSurface.withAlpha(179),
            ),
            const SizedBox(height: 10),
            Text(
              emptyText,
              style: TextStyle(color: colorScheme.onSurface.withAlpha(204)),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(16)),
        itemCount: posts.length + (loadingMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= posts.length) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: context.rs(12)),
              child: Center(
                child: CircularProgressIndicator(
                  color: colorScheme.primary.withAlpha(180),
                ),
              ),
            );
          }
          final raw = posts[i];
          if (raw is! Map) return const SizedBox.shrink();
          // WHY: Rendering rows should not clone full post maps on each build.
          final p = raw is Map<String, dynamic>
              ? raw
              : raw.cast<String, dynamic>();
          return Padding(
            padding: EdgeInsets.only(bottom: context.rs(12)),
            child: _PostCard(
              post: p,
              onLoad: onRefresh,
              onOpenAuthorProfile: _openUserProfileById,
              onUpdate: (update) => onUpdate(i, update),
              onLike: () {
                final postId = (p["id"] as num?)?.toInt();
                if (postId == null) return;
                _upvotePostFromFeed(postId);
              },
              canDelete: canDelete(p),
              onDelete: () {
                final id = (p["id"] as num?)?.toInt();
                if (id == null) return;
                onDelete(i, id);
              },
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final sub = widget.sub ?? const <String, dynamic>{};
    final name = (sub["subject_name"] ?? widget.subName).toString();
    final category = (sub["category"] ?? "").toString();
    final description = _readString(sub, const [
      "description",
      "about",
      "summary",
    ], "مجتمع طلابي لمشاركة الخبرات والمشاريع والنقاشات");
    final coverUrl = _readString(sub, const [
      "cover_url",
      "cover",
      "image_url",
      "image",
    ], "");
    final members = _members;
    final postsCount = _readInt(sub, const [
      "posts",
      "posts_count",
      "post_count",
    ], _posts.length);
    final myPostsCount = _myPostsCountForHeader(sub);
    final isMember = _isMember;
    final accent = _colorForName(name);
    final icon = _iconForName(name, category);
    final hasCover = coverUrl.trim().isNotEmpty;
    final postsContent = _buildPostsContent(
      posts: _posts,
      loading: _loading,
      error: _error,
      loadingMore: _loadingMore,
      onRefresh: () => _load(q: _q, reset: true),
      onRetry: () => _load(q: _q),
      emptyText: "مفيش بوستات لسه، كن أول من يضيف بوست!",
      onUpdate: (i, update) {
        setState(() {
          final updatePostId = (update["id"] as num?)?.toInt();
          if (updatePostId != null) {
            if (update["deleted"] == true) {
              _applyPostPatchById(
                postId: updatePostId,
                patch: const {},
                remove: true,
              );
              return;
            }
            _applyPostPatchById(postId: updatePostId, patch: update);
            return;
          }
          if (update["deleted"] == true) {
            final postId = (_posts[i] is Map)
                ? ((_posts[i]["id"] as num?)?.toInt())
                : null;
            if (postId != null) {
              _applyPostPatchById(
                postId: postId,
                patch: const {},
                remove: true,
              );
            } else if (i >= 0 && i < _posts.length) {
              _posts.removeAt(i);
            }
            return;
          }
          final postId = (_posts[i] is Map)
              ? ((_posts[i]["id"] as num?)?.toInt())
              : null;
          if (postId != null) {
            _applyPostPatchById(postId: postId, patch: update);
          } else {
            final current = Map<String, dynamic>.from(_posts[i] as Map);
            current.addAll(update);
            _posts[i] = current;
          }
        });
        unawaited(_persistFirstPageCache());
      },
      canDelete: _canDeletePost,
      onDelete: _deletePost,
    );
    final myPostsContent = _buildPostsContent(
      posts: _myPosts,
      loading: _myLoading,
      error: _myError,
      loadingMore: _myLoadingMore,
      onRefresh: () => _loadMy(q: _myQ, reset: true),
      onRetry: () => _loadMy(q: _myQ, reset: true),
      emptyText: "مافيش منشورات ليك لسه.",
      onUpdate: (i, update) {
        setState(() {
          final updatePostId = (update["id"] as num?)?.toInt();
          if (updatePostId != null) {
            if (update["deleted"] == true) {
              _applyPostPatchById(
                postId: updatePostId,
                patch: const {},
                remove: true,
              );
              return;
            }
            _applyPostPatchById(postId: updatePostId, patch: update);
            return;
          }
          if (update["deleted"] == true) {
            final postId = (_myPosts[i] is Map)
                ? ((_myPosts[i]["id"] as num?)?.toInt())
                : null;
            if (postId != null) {
              _applyPostPatchById(
                postId: postId,
                patch: const {},
                remove: true,
              );
            } else if (i >= 0 && i < _myPosts.length) {
              _myPosts.removeAt(i);
            }
            return;
          }
          final postId = (_myPosts[i] is Map)
              ? ((_myPosts[i]["id"] as num?)?.toInt())
              : null;
          if (postId != null) {
            _applyPostPatchById(postId: postId, patch: update);
          } else {
            final current = Map<String, dynamic>.from(_myPosts[i] as Map);
            current.addAll(update);
            _myPosts[i] = current;
          }
        });
        unawaited(_persistFirstPageCache());
      },
      canDelete: _canDeletePost,
      onDelete: _deleteMyPost,
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).pop(_result());
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text(name),
        ),
        floatingActionButton: Container(
          width: context.rs(58),
          height: context.rs(58),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colorScheme.primary, Color.lerp(colorScheme.primary, Colors.black, 0.2)!],
            ),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withAlpha(isDark ? 90 : 40),
                blurRadius: context.rs(16),
                offset: Offset(0, context.rs(10)),
              ),
            ],
          ),
          child: FloatingActionButton(
            backgroundColor: Colors.transparent,
            elevation: 0,
            onPressed: () async {
              if (!isMember) {
                _snack("لازم تنضم للجروب الأول علشان تقدر تنشر");
                return;
              }
              final created = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => CreatePostScreen(
                    subId: widget.subId,
                    subName: widget.subName,
                  ),
                ),
              );
              if (created == true) {
                _load();
                if (_selectedTab == 3 || _myLoaded) {
                  _loadMy(q: _myQ, reset: true);
                }
              }
            },
            tooltip: "بوست جديد",
            child: Icon(Icons.edit_rounded, size: context.rs(24), color: Colors.white),
          ),
        ),
        body: Stack(
          children: [
            const AuroraBackground(),
            SafeArea(
              child: Column(
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _showHeader
                        ? Column(
                            children: [
                              SizedBox(height: context.rs(8)),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  context.rs(16),
                                  0,
                                  context.rs(16),
                                  context.rs(12),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(context.rs(30)),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topRight,
                                              end: Alignment.bottomLeft,
                                              colors: [
                                                colorScheme.surface,
                                                Color.lerp(colorScheme.surface, colorScheme.primary, 0.08)!,
                                              ],
                                            ),
                                            border: Border.all(
                                              color: colorScheme.onSurface.withAlpha(isDark ? 16 : 15),
                                            ),
                                            boxShadow: isDark
                                              ? [
                                                  BoxShadow(
                                                    color: Colors.black.withAlpha(120),
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 8),
                                                  ),
                                                ]
                                              : [
                                                  BoxShadow(
                                                    color: Colors.black.withAlpha(40),
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 6),
                                                  ),
                                                  BoxShadow(
                                                    color: Colors.black.withAlpha(15),
                                                    blurRadius: 24,
                                                    offset: const Offset(0, 12),
                                                  ),
                                                ],
                                          ),
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: [
                                                  accent.withAlpha(isDark ? 34 : 15),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (hasCover)
                                        Positioned.fill(
                                          child: Opacity(
                                            opacity: isDark ? 0.6 : 0.8,
                                            child: Image.network(
                                              coverUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const SizedBox.shrink(),
                                            ),
                                          ),
                                        ),
                                      // Geometric patterns overlay - no halo background
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.only(
                                            bottomLeft: Radius.circular(context.rs(28)),
                                            bottomRight: Radius.circular(context.rs(28)),
                                          ),
                                          child: Container(
                                            height: context.rs(130),
                                            decoration: BoxDecoration(
                                              color: Colors.transparent,
                                            ),
                                            child: CustomPaint(
                                              painter: ForumGroupDecorator(
                                                groupIndex: widget.subId,
                                                isDark: isDark,
                                                accentColor: _colorForName(name),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.all(context.rs(16)),
                                        child: Directionality(
                                          textDirection: TextDirection.rtl,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Row(
                                                textDirection:
                                                    TextDirection.ltr,
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                    onTap: _joining
                                                        ? null
                                                        : _toggleMembership,
                                                    child: Container(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                            horizontal: context.rs(12),
                                                            vertical: context.rs(6),
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: isDark ? Colors.black.withAlpha(80) : colorScheme.primary.withAlpha(20),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                        border: Border.all(
                                                          color: isDark ? Colors.white.withAlpha(32) : colorScheme.primary.withAlpha(40),
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            isMember
                                                                ? "عضو"
                                                                : "انضم",
                                                            style: TextStyle(
                                                              color: isDark ? Colors.white : colorScheme.primary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              fontSize: context.sp(14, min: 12, max: 16),
                                                            ),
                                                          ),
                                                          SizedBox(
                                                            width: context.rs(6),
                                                          ),
                                                          _joining
                                                              ? SizedBox(
                                                                  width: context.rs(14),
                                                                  height: context.rs(14),
                                                                  child: CircularProgressIndicator(
                                                                    strokeWidth:
                                                                        2,
                                                                    color: isDark ? Colors.white : colorScheme.primary,
                                                                  ),
                                                                )
                                                              : Icon(
                                                                  isMember
                                                                      ? Icons
                                                                            .check
                                                                      : Icons
                                                                            .add,
                                                                  color: Colors.white,
                                                                  size: context.rs(16),
                                                                ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    width: context.rs(56),
                                                    height: context.rs(56),
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                        begin:
                                                            Alignment.topLeft,
                                                        end: Alignment
                                                            .bottomRight,
                                                        colors: [
                                                          accent.withAlpha(240),
                                                          accent.withAlpha(170),
                                                        ],
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            context.rs(18),
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      icon,
                                                      color: Colors.white,
                                                      size: context.rs(30),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              SizedBox(height: context.rs(12)),
                                              Text(
                                                name,
                                                textAlign: TextAlign.right,
                                                style: TextStyle(
                                                  color: isDark ? Colors.white : Colors.black,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: context.sp(20, min: 18, max: 24),
                                                ),
                                              ),
                                              SizedBox(height: context.rs(4)),
                                              Text(
                                                category.isNotEmpty
                                                    ? category
                                                    : "مجتمع طلابي",
                                                textAlign: TextAlign.right,
                                                style: TextStyle(
                                                  color: isDark ? Colors.white.withAlpha(200) : Colors.black87,
                                                  fontSize: context.sp(12, min: 10, max: 14),
                                                ),
                                              ),
                                              SizedBox(height: context.rs(12)),
                                              _buildStatsBar(
                                                members: members,
                                                posts: postsCount,
                                                myPosts: myPostsCount,
                                                accent: accent,
                                              ),
                                              SizedBox(height: context.rs(12)),
                                              Text(
                                                description,
                                                textAlign: TextAlign.right,
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white.withAlpha(
                                                    220,
                                                  ),
                                                  fontSize: context.sp(14, min: 12, max: 16),
                                                  height: 1.4,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                  _buildTabs(),
                  SizedBox(height: context.rs(8)),
                  Padding(
                    padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(16)),
                    child: TextField(
                      controller: _searchController,
                      style: TextStyle(color: colorScheme.onSurface),
                      textInputAction: TextInputAction.search,
                      inputFormatters: [LengthLimitingTextInputFormatter(80)],
                      onChanged: _onMemberQueryChanged,
                      onSubmitted: (v) {
                        if (_selectedTab == 1) {
                          _load(q: v.trim(), reset: true);
                        } else if (_selectedTab == 2) {
                          _memberQueryDebounce?.cancel();
                          _setMemberQueryNow(v);
                        } else if (_selectedTab == 3) {
                          _loadMy(q: v.trim(), reset: true);
                        }
                      },
                      decoration: InputDecoration(
                        hintText: _selectedTab == 2
                            ? "ابحث ي الأعضاء…"
                            : _selectedTab == 3
                            ? "ابحث ي منشوراتي…"
                            : "ابحث في البوستات…",
                        hintStyle: TextStyle(
                          color: colorScheme.onSurface.withAlpha(120),
                          fontSize: context.sp(14, min: 12, max: 16),
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: colorScheme.onSurface.withAlpha(120),
                          size: context.rs(22),
                        ),
                        suffixIcon:
                            _q.isNotEmpty ||
                                _memberQuery.isNotEmpty ||
                                _myQ.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  if (_selectedTab == 1) {
                                    _load(q: "", reset: true);
                                  } else if (_selectedTab == 2) {
                                    _memberQueryDebounce?.cancel();
                                    _setMemberQueryNow("");
                                  } else if (_selectedTab == 3) {
                                    _loadMy(q: "", reset: true);
                                  }
                                },
                                icon: Icon(
                                  Icons.close,
                                  color: colorScheme.onSurface.withAlpha(150),
                                  size: context.rs(20),
                                ),
                              )
                            : null,
                        filled: true,
                        fillColor: colorScheme.surface,
                        contentPadding: EdgeInsets.symmetric(horizontal: context.rs(16), vertical: context.rs(12)),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(context.rs(16)),
                          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(context.rs(16)),
                          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(context.rs(16)),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _selectedTab == 1
                        ? postsContent
                        : _selectedTab == 2
                        ? _buildMembersContent()
                        : _selectedTab == 3
                        ? myPostsContent
                        : _buildPlaceholderTab(description),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final Future<void> Function() onLoad;
  final Future<void> Function(int userId)? onOpenAuthorProfile;
  final void Function(Map<String, dynamic> update)? onUpdate;
  final VoidCallback? onLike;
  final bool canDelete;
  final VoidCallback? onDelete;

  const _PostCard({
    required this.post,
    required this.onLoad,
    this.onOpenAuthorProfile,
    this.onUpdate,
    this.onLike,
    this.canDelete = false,
    this.onDelete,
  });

  String _timeText(dynamic raw) {
    final value = raw?.toString();
    if (value == null || value.trim().isEmpty) return "الآن";

    final trimmed = value.trim();
    final hasTimezone = RegExp(r"(Z|[+-]\d{2}:\d{2})$").hasMatch(trimmed);
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return "الآن";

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

    final diff = DateTime.now().difference(serverDateTime.toLocal());
    if (diff.isNegative || diff.inSeconds < 60) return "الآن";
    if (diff.inMinutes < 60) return "منذ ${diff.inMinutes} دقيقة";
    if (diff.inHours < 24) return "منذ ${diff.inHours} ساعة";
    if (diff.inDays < 30) return "منذ ${diff.inDays} يوم";
    return "منذ ${diff.inDays ~/ 30} شهر";
  }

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

  bool _isLiked(Map<String, dynamic> data) {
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
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: glowColor.withAlpha(120),
            blurRadius: 9,
            spreadRadius: 0.55,
          ),
        ],
      ),
      child: Icon(icon, size: 10.5, color: iconColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final body = post["body"]?.toString() ?? "";
    final author = post["author_name"]?.toString() ?? "طالب";
    final votes = post["upvotes"]?.toString() ?? "0";
    final comments =
        post["comments_count"] ??
        post["comment_count"] ??
        post["comments"] ??
        post["commentsCount"] ??
        0;
    final createdAt = _timeText(post["created_at"]);
    final avatarUrl = _resolveAvatar(post["author_avatar"] ?? post["avatar"]);
    final isLiked = _isLiked(post);
    final authorIsOwner = _toBool(post["author_is_owner"]);
    final authorIsAdmin =
        !authorIsOwner &&
        (_toBool(post["author_is_admin"]) ||
            _toBool(post["author_is_sub_admin"]));
    final roleBadge = _authorRoleBadge(
      isOwner: authorIsOwner,
      isAdmin: authorIsAdmin,
    );
    final roleGlow = _roleGlowColor(
      isOwner: authorIsOwner,
      isAdmin: authorIsAdmin,
    );
    final authorId =
        (post["author_id"] as num?)?.toInt() ??
        (post["user_id"] as num?)?.toInt();

    Future<void> openDetails() async {
      HapticFeedback.lightImpact();
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(builder: (_) => PostDetailsScreen(post: post)),
      );
      if (result != null) {
        onUpdate?.call(result);
      }
    }

    return HomeSurfaceCard(
      padding: EdgeInsets.fromLTRB(context.rs(16), context.rs(14), context.rs(16), context.rs(12)),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: openDetails,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                textDirection: TextDirection.ltr,
                children: [
                  if (canDelete)
                    PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert,
                        color: colorScheme.onSurface.withAlpha(200),
                        size: context.rs(24),
                      ),
                      onSelected: (v) {
                        if (v == "delete") onDelete?.call();
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: "delete",
                          child: Text(
                            "حذف المنشور",
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: context.sp(14, min: 12, max: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const Spacer(),
                  InkWell(
                    onTap: (authorId == null || onOpenAuthorProfile == null)
                        ? null
                        : () => onOpenAuthorProfile!(authorId),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: EdgeInsets.all(context.rs(2)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.ltr,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                author,
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontSize: context.sp(13, min: 11, max: 15),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: context.rs(2)),
                              Text(
                                createdAt.isEmpty ? "الآن" : createdAt,
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: colorScheme.onSurface.withAlpha(150),
                                  fontSize: context.sp(11, min: 9, max: 13),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(width: context.rs(8)),
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: roleBadge == null
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: roleGlow.withAlpha(isDark ? 140 : 60),
                                            blurRadius: context.rs(12),
                                            spreadRadius: context.rs(1.5),
                                          ),
                                        ],
                                ),
                                child: UserAvatar(
                                  imageUrl: avatarUrl,
                                  size: context.rs(36),
                                  initials: _initials(author),
                                  backgroundColor: const Color(
                                    0xFFFF8A3D,
                                  ).withAlpha(230),
                                  initialsColor: Colors.white,
                                  iconSize: context.rs(14),
                                  borderWidth: roleBadge == null ? 0 : context.rs(1.8),
                                  borderColor: roleBadge == null
                                      ? Colors.transparent
                                      : roleGlow.withAlpha(190),
                                ),
                              ),
                              if (roleBadge != null)
                                Positioned(
                                  right: -context.rs(4),
                                  top: -context.rs(7),
                                  child: roleBadge,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.rs(8)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (body.trim().isNotEmpty) ...[
                    SizedBox(height: context.rs(2)),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        body,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          color: colorScheme.onSurface.withAlpha(210),
                          fontSize: context.sp(14, min: 12, max: 16),
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                  SizedBox(height: context.rs(12)),
                  Container(height: 1, color: colorScheme.onSurface.withAlpha(20)),
                  SizedBox(height: context.rs(10)),
                  Row(
                    children: [
                      InkWell(
                        onTap: onLike,
                        borderRadius: BorderRadius.circular(context.rs(8)),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: context.rs(2),
                            vertical: context.rs(2),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isLiked
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border,
                                size: context.rs(18),
                                color: isLiked
                                    ? const Color(0xFFFF5D73)
                                    : colorScheme.onSurface.withAlpha(180),
                              ),
                              SizedBox(width: context.rs(6)),
                              Text(
                                "$votes",
                                style: TextStyle(
                                  color: colorScheme.onSurface.withAlpha(200),
                                  fontWeight: FontWeight.w700,
                                  fontSize: context.sp(14, min: 12, max: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: context.rs(16)),
                      Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: context.rs(18),
                            color: colorScheme.onSurface.withAlpha(180),
                          ),
                          SizedBox(width: context.rs(6)),
                          Text(
                            "$comments",
                            style: TextStyle(
                              color: colorScheme.onSurface.withAlpha(200),
                              fontWeight: FontWeight.w700,
                              fontSize: context.sp(14, min: 12, max: 16),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
