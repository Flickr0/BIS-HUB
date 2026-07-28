import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:bis_alazhar/core/utils/app_icons.dart";
import "package:url_launcher/url_launcher.dart";

import "package:bis_alazhar/core/utils/app_responsive.dart";
import "../../../app/widgets/aurora_background.dart";
import "../../../app/theme_tokens.dart";
import "../../api/endpoints.dart";
import "../forum/forum_api.dart";
import "../../../app/widgets/user_avatar.dart";

class PublicUserProfileScreen extends StatefulWidget {
  const PublicUserProfileScreen({
    super.key,
    required this.userId,
    this.initialProfile,
  });

  final int userId;
  final Map<String, dynamic>? initialProfile;

  @override
  State<PublicUserProfileScreen> createState() =>
      _PublicUserProfileScreenState();
}

class _PublicUserProfileScreenState extends State<PublicUserProfileScreen>
    with WidgetsBindingObserver {
  static const Duration _staleProfileWindow = Duration(minutes: 2);

  Map<String, dynamic>? _profile;
  bool _loading = true;
  String? _error;
  Future<void>? _inFlightRefresh;
  DateTime? _lastSuccessfulRefreshAt;

  bool _hasFullProfilePayload(Map<String, dynamic> payload) {
    const requiredKeys = <String>{
      "full_name",
      "university_id",
      "bio",
      "phone",
      "email",
      "whatsapp_link",
      "facebook_link",
      "instagram_link",
      "linkedin_link",
      "x_link",
      "study_year",
      "study_group",
    };
    return requiredKeys.every(payload.containsKey);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (widget.initialProfile != null &&
        widget.initialProfile!.isNotEmpty &&
        _hasFullProfilePayload(widget.initialProfile!)) {
      _profile = Map<String, dynamic>.from(widget.initialProfile!);
    }

    _loading = _profile == null;
    unawaited(_refreshProfile(showLoaderIfEmpty: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // WHY: Refresh only when app resumes and local data is stale.
      unawaited(_refreshProfile());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refreshProfile({
    bool showLoaderIfEmpty = false,
    bool force = false,
  }) {
    if (!force && _profile != null && !_isStale()) {
      return Future.value();
    }
    if (_inFlightRefresh != null) return _inFlightRefresh!;

    final future = _refreshProfileImpl(
      showLoaderIfEmpty: showLoaderIfEmpty,
    ).whenComplete(() => _inFlightRefresh = null);

    _inFlightRefresh = future;
    return future;
  }

  bool _isStale() {
    final last = _lastSuccessfulRefreshAt;
    if (last == null) return true;
    return DateTime.now().difference(last) >= _staleProfileWindow;
  }

  Future<void> _manualRefresh() {
    // WHY: Manual trigger replaces aggressive polling while preserving control.
    return _refreshProfile(force: true, showLoaderIfEmpty: _profile == null);
  }

  Future<void> _refreshProfileImpl({required bool showLoaderIfEmpty}) async {
    if (!mounted) return;

    if (showLoaderIfEmpty && _profile == null && !_loading) {
      setState(() => _loading = true);
    }
    if (_profile == null && _error != null) {
      setState(() => _error = null);
    }

    try {
      final fresh = await ForumApi.getUserPublicProfile(userId: widget.userId);
      if (!mounted) return;

      final next = Map<String, dynamic>.from(fresh);
      final previous = _profile;
      if (!next.containsKey("is_sub_admin") &&
          previous != null &&
          previous.containsKey("is_sub_admin")) {
        next["is_sub_admin"] = previous["is_sub_admin"];
      }
      final changed = _profile == null || !mapEquals(_profile, next);
      _lastSuccessfulRefreshAt = DateTime.now();

      if (changed || _error != null) {
        setState(() {
          if (changed) {
            _profile = next;
          }
          _error = null;
        });
      }
    } catch (_) {
      if (!mounted) return;
      if (_profile == null) {
        if (_error != "Failed to load profile") {
          setState(() => _error = "Failed to load profile");
        }
      }
    } finally {
      if (!mounted) return;
      if (_loading) {
        setState(() => _loading = false);
      }
    }
  }

  String? _resolveAvatar(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s == "male" || s == "female") return null;
    if (s.startsWith("http")) return s;
    return "${Endpoints.baseUrl}$s";
  }

  String? _normalizeLink(dynamic raw, {bool whatsapp = false}) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    if (value.isEmpty) return null;
    if (value.startsWith("http://") || value.startsWith("https://")) {
      return value;
    }
    if (whatsapp) {
      final digits = value.replaceAll(RegExp(r"[^\d]"), "");
      if (digits.isEmpty) return null;
      return "https://wa.me/$digits";
    }
    return "https://$value";
  }

  Future<void> _openLink(BuildContext context, String? link) async {
    if (link == null || link.isEmpty) return;
    final uri = Uri.tryParse(link);
    if (uri == null) return;

    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Could not open link")));
    }
  }

  bool _toBool(dynamic raw) {
    if (raw == null) return false;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    return s == "1" || s == "true" || s == "yes";
  }

  Widget _infoCard({
    required IconData icon,
    required Color accent,
    required String title,
    required String value,
    String emptyLabel = "Not added yet",
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final normalizedValue = value.trim();
    final isEmpty = normalizedValue.isEmpty || normalizedValue == "-";
    final cardRadius = context.rs(AppRadius.card, min: 20, max: 34);
    final horizontalPadding = context.rs(14, min: 10, max: 14);
    final verticalPadding = context.rs(11, min: 8, max: 11);
    final iconBox = context.rs(50, min: 38, max: 50);
    final iconSize = context.rs(25, min: 18, max: 25);
    final titleSize = context.sp(12, min: 10, max: 12);
    final valueSize = context.sp(15, min: 12.5, max: 15);
    final gap = context.rs(12, min: 8, max: 12);

    return Container(
      margin: EdgeInsets.only(bottom: context.rs(12, min: 8, max: 12)),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 22 : 12)),
        boxShadow: isDark ? [] : [
          BoxShadow(
            color: Colors.black.withAlpha(15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isEmpty
                  ? colorScheme.onSurface.withAlpha(10)
                  : accent.withAlpha(isDark ? 35 : 20),
            ),
            child: Icon(
              icon,
              color: isEmpty ? colorScheme.onSurface.withAlpha(120) : accent,
              size: iconSize,
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colorScheme.onSurface.withAlpha(160),
                    fontSize: titleSize,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: context.rs(4, min: 2, max: 4)),
                if (isEmpty)
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: context.rs(14, min: 12, max: 14),
                        color: colorScheme.onSurface.withAlpha(100),
                      ),
                      SizedBox(width: context.rs(6, min: 4, max: 6)),
                      Expanded(
                        child: Text(
                          emptyLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colorScheme.onSurface.withAlpha(120),
                            fontSize: context.sp(13, min: 11.5, max: 13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    normalizedValue,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: valueSize,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectButton({
    required VoidCallback? onTap,
    required Color glow,
    required Widget child,
    required double size,
    bool enabled = true,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? colorScheme.surface : Colors.grey.withAlpha(20),
          border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 30 : 15)),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: glow.withAlpha(isDark ? 120 : 60),
                    blurRadius: isDark ? 22 : 12,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Center(child: child),
      ),
    );
  }

  Widget _buildBody(BuildContext context, {required Widget child}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () => unawaited(_manualRefresh()),
          child: const Text("Profile"),
        ),
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(child: child),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    if (_loading && profile == null) {
      return _buildBody(
        context,
        child: Center(child: CircularProgressIndicator(color: colorScheme.primary)),
      );
    }

    if (_error != null && profile == null) {
      return _buildBody(
        context,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, style: TextStyle(color: colorScheme.onSurface)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _manualRefresh,
                child: const Text("Retry"),
              ),
            ],
          ),
        ),
      );
    }

    final data = profile ?? <String, dynamic>{};
    final name = (data["full_name"] ?? "User").toString();
    final uni = (data["university_id"] ?? "-").toString();
    final phone = (data["phone"] ?? "-").toString().trim();
    final email = (data["email"] ?? "-").toString().trim();
    final bio = (data["bio"] ?? "-").toString().trim();
    final avatarUrl = _resolveAvatar(data["avatar"]);
    final isOwner = _toBool(data["is_owner"]) || uni == "20266197";
    final isSystemAdmin = _toBool(data["is_admin"]);
    final isSubAdmin = _toBool(data["is_sub_admin"]);
    final isAdmin = !isOwner && (isSystemAdmin || isSubAdmin);

    final roleGlowColor = isOwner
        ? const Color(0xFFFFCC57)
        : isAdmin
        ? const Color(0xFF5CB8FF)
        : const Color(0xFF0C8BFF);
    final roleChipGradient = isOwner
        ? const [Color(0xFF3A2A02), Color(0xFF8F6A14)]
        : const [Color(0xFF102D57), Color(0xFF1D66A6)];
    final roleChipBorder = isOwner
        ? const Color(0xFFFFD67A)
        : const Color(0xFF79C9FF);
    final roleChipText = isOwner
        ? "APP OWNER"
        : (isSystemAdmin ? "ADMIN" : "GROUP ADMIN");
    final roleIcon = isOwner
        ? Icons.workspace_premium_rounded
        : Icons.verified_rounded;
    final roleIconColor = isOwner
        ? const Color(0xFF5A3B00)
        : const Color(0xFF0B2A4F);

    final whatsapp = _normalizeLink(data["whatsapp_link"], whatsapp: true);
    final facebook = _normalizeLink(data["facebook_link"]);
    final instagram = _normalizeLink(data["instagram_link"]);
    final linkedin = _normalizeLink(data["linkedin_link"]);
    final xLink = _normalizeLink(data["x_link"]);
    final isContactEmpty =
        (phone.isEmpty || phone == "-") && (email.isEmpty || email == "-");
    final isSocialEmpty =
        whatsapp == null && facebook == null && instagram == null &&
        linkedin == null && xLink == null;
    final hidePrivate = _toBool(data["hide_private_info"]) ||
        (isContactEmpty && isSocialEmpty);

    final screenWidth = MediaQuery.sizeOf(context).width;

    final horizontalPadding = context.rs(18, min: 12, max: 18);
    final avatarOuterSize = context.rs(138, min: 98, max: 138);
    final avatarInnerSize = context.rs(122, min: 86, max: 122);
    final avatarGlow = context.rs(22, min: 10, max: 22);
    final statusSize = context.rs(24, min: 16, max: 24);
    final nameFontSize = context.sp(23, min: 22, max: 23);
    final connectTitleSize = context.sp(20, min: 15, max: 20);
    final connectButtonSize = context.rs(58, min: 44, max: 58);
    final connectInSize = context.sp(28, min: 20, max: 28);

    return _buildBody(
      context,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          context.rs(8, min: 4, max: 8),
          horizontalPadding,
          context.rs(18, min: 14, max: 18),
        ),
        children: [
          SizedBox(height: context.rs(4, min: 2, max: 4)),
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: avatarOuterSize,
                  height: avatarOuterSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: roleGlowColor.withAlpha(isOwner ? 135 : 120),
                        blurRadius: avatarGlow,
                        spreadRadius: isOwner ? 3 : (isAdmin ? 2.5 : 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: UserAvatar(
                      imageUrl: avatarUrl,
                      size: avatarInnerSize,
                      initials: name.isEmpty ? "?" : name[0],
                      backgroundColor: colorScheme.surface,
                      borderColor: colorScheme.surface,
                      borderWidth: context.rs(3, min: 2, max: 3),
                      iconSize: context.rs(42, min: 28, max: 42),
                    ),
                  ),
                ),
                if (isOwner || isAdmin)
                  Positioned(
                    left: context.rs(2, min: 0, max: 2),
                    top: context.rs(4, min: 2, max: 4),
                    child: Container(
                      width: context.rs(30, min: 22, max: 30),
                      height: context.rs(30, min: 22, max: 30),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isOwner
                              ? const [Color(0xFFFFF1A8), Color(0xFFFFB423)]
                              : const [Color(0xFFA7DEFF), Color(0xFF54AFFF)],
                        ),
                        border: Border.all(
                          color: isOwner
                              ? const Color(0xFF352300)
                              : const Color(0xFF0A2A55),
                          width: context.rs(1.2, min: 1, max: 1.2),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: roleGlowColor.withAlpha(isOwner ? 150 : 120),
                            blurRadius: context.rs(12, min: 8, max: 12),
                            spreadRadius: context.rs(
                              0.8,
                              min: 0.4,
                              max: 0.8,
                            ),
                          ),
                        ],
                      ),
                      child: Icon(
                        roleIcon,
                        color: roleIconColor,
                        size: context.rs(18, min: 12, max: 18),
                      ),
                    ),
                  ),
                Positioned(
                  right: context.rs(8, min: 5, max: 8),
                  bottom: context.rs(12, min: 8, max: 12),
                  child: Container(
                    width: statusSize,
                    height: statusSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF1ED760),
                      border: Border.all(
                        color: colorScheme.surface,
                        width: context.rs(3, min: 2, max: 3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.rs(14, min: 8, max: 14)),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: screenWidth - (horizontalPadding * 2),
              ),
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: nameFontSize,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
          SizedBox(height: context.rs(10, min: 6, max: 10)),
          if (isOwner || isAdmin) ...[
            SizedBox(height: context.rs(8, min: 5, max: 8)),
            Center(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.rs(12, min: 9, max: 12),
                  vertical: context.rs(6, min: 4, max: 6),
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: roleChipGradient,
                  ),
                  border: Border.all(color: roleChipBorder.withAlpha(175)),
                  boxShadow: [
                    BoxShadow(
                      color: roleGlowColor.withAlpha(isOwner ? 70 : 50),
                      blurRadius: context.rs(14, min: 8, max: 14),
                      spreadRadius: context.rs(0.8, min: 0.4, max: 0.8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isOwner
                          ? Icons.auto_awesome_rounded
                          : Icons.shield_rounded,
                      color: isOwner
                          ? const Color(0xFFFFE9A8)
                          : const Color(0xFFBCE4FF),
                      size: context.rs(14, min: 11, max: 14),
                    ),
                    SizedBox(width: context.rs(6, min: 4, max: 6)),
                    Text(
                      roleChipText,
                      style: TextStyle(
                        color: isOwner
                            ? const Color(0xFFFFF3CB)
                            : const Color(0xFFE0F4FF),
                        fontSize: context.sp(11.5, min: 9.5, max: 11.5),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          SizedBox(height: context.rs(16, min: 10, max: 16)),
          _infoCard(
            icon: Icons.info_outline,
            accent: const Color(0xFF8B96FF),
            title: "BIO",
            value: bio,
            emptyLabel: "Add a short bio",
          ),
          _infoCard(
            icon: Icons.class_outlined,
            accent: const Color(0xFF7B5CFF),
            title: "الفرقة الدراسية",
            value: data["study_year"] != null && data["study_group"] != null
                ? "Year ${data["study_year"]} - Group ${data["study_group"]}"
                : "Year 1 - Group A",
            emptyLabel: "Not set",
          ),
          if (!hidePrivate)
            _infoCard(
              icon: Icons.phone_android_rounded,
              accent: const Color(0xFF2EE59D),
              title: "MOBILE",
              value: phone,
              emptyLabel: "No mobile number",
            ),
          if (!hidePrivate)
            _infoCard(
              icon: Icons.email_outlined,
              accent: const Color(0xFFFFA24A),
              title: "EMAIL",
              value: email,
              emptyLabel: "No email address",
            ),
          if (!hidePrivate)
            _infoCard(
              icon: Icons.alternate_email_rounded,
              accent: const Color(0xFFB77DFF),
              title: "USERNAME",
              value: uni,
            ),
          if (!hidePrivate) ...[
            SizedBox(height: context.rs(10, min: 6, max: 10)),
            Text(
              "CONNECT",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.onSurface.withAlpha(178),
                fontSize: connectTitleSize,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(height: context.rs(12, min: 8, max: 12)),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: context.rs(10, min: 8, max: 10),
              runSpacing: context.rs(10, min: 8, max: 10),
              children: [
                _connectButton(
                  onTap: () => _openLink(context, instagram),
                  enabled: instagram != null,
                  glow: const Color(0xFFFF3CA6),
                  size: connectButtonSize,
                  child: Icon(
                    AppIcons.instagram,
                    color: isDark ? Colors.white.withAlpha(instagram != null ? 235 : 90) : colorScheme.onSurface.withAlpha(instagram != null ? 235 : 90),
                    size: context.rs(24, min: 18, max: 24),
                  ),
                ),
                _connectButton(
                  onTap: () => _openLink(context, facebook),
                  enabled: facebook != null,
                  glow: const Color(0xFF2D7CFF),
                  size: connectButtonSize,
                  child: Icon(
                    Icons.facebook,
                    color: isDark ? Colors.white.withAlpha(facebook != null ? 235 : 90) : colorScheme.onSurface.withAlpha(facebook != null ? 235 : 90),
                    size: context.rs(30, min: 22, max: 30),
                  ),
                ),
                _connectButton(
                  onTap: () => _openLink(context, whatsapp),
                  enabled: whatsapp != null,
                  glow: const Color(0xFF13D36E),
                  size: connectButtonSize,
                  child: Icon(
                    AppIcons.whatsapp,
                    color: isDark ? Colors.white.withAlpha(whatsapp != null ? 235 : 90) : colorScheme.onSurface.withAlpha(whatsapp != null ? 235 : 90),
                    size: context.rs(24, min: 18, max: 24),
                  ),
                ),
                _connectButton(
                  onTap: () => _openLink(context, xLink),
                  enabled: xLink != null,
                  glow: const Color(0xFF3B8DFF),
                  size: connectButtonSize,
                  child: Icon(
                    AppIcons.xTwitter,
                    color: isDark ? Colors.white.withAlpha(xLink != null ? 235 : 90) : colorScheme.onSurface.withAlpha(xLink != null ? 235 : 90),
                    size: context.rs(23, min: 17, max: 23),
                  ),
                ),
                _connectButton(
                  onTap: () => _openLink(context, linkedin),
                  enabled: linkedin != null,
                  glow: const Color(0xFF0984FF),
                  size: connectButtonSize,
                  child: Text(
                    "in",
                    style: TextStyle(
                      color: isDark ? Colors.white.withAlpha(linkedin != null ? 235 : 90) : colorScheme.onSurface.withAlpha(linkedin != null ? 235 : 90),
                      fontSize: connectInSize,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.rs(24, min: 18, max: 24)),
          ],
        ],
      ),
    );
  }
}



