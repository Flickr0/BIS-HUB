import "package:bis_alazhar/app/theme_tokens.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:provider/provider.dart";

import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/user_avatar.dart";
import "package:bis_alazhar/core/storage/token_storage.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";

import "../auth/login_screen.dart";
import "../forum/forum_api.dart";
import "../notifications/controllers/notifications_controller.dart";
import "../notifications/notifications_api.dart";
import "../notes/controllers/notes_controller.dart";
import "controllers/profile_controller.dart";
import "edit_profile_screen.dart";
import "profile_api.dart";
import "../../api/endpoints.dart";

class ProfileScreen extends StatefulWidget {
  final ProfileApi api;
  final String token;
  const ProfileScreen({super.key, required this.api, required this.token});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _bootstrapped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootstrapped) return;
    _bootstrapped = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileController>().ensureLoaded(
        token: widget.token,
        api: widget.api,
      );
    });
  }

  String? _resolveAvatar(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s == "male" || s == "female") return null;
    if (s.startsWith("http")) return s;
    return "${Endpoints.baseUrl}$s";
  }

  Future<void> _logout() async {
    await _resetSessionAndRedirect();
  }

  Future<void> _resetSessionAndRedirect() async {
    // 1. Clear Local Controllers/Cache
    await context.read<ProfileController>().clearAll().catchError((_) {});
    await context.read<NotificationsController>().clearAll().catchError((_) {});
    await context.read<NotesController>().clearAll().catchError((_) {});
    ForumApi.clearSubsCache();
    NotificationsApi.clearCache();

    // 2. Sign out from Firebase (works on both platforms)
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    // 3. Sign out from Google (only mobile, web uses Firebase popup)
    if (!kIsWeb) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }

    // 4. Clear Token Storage
    try {
      await TokenStorage.clear();
    } catch (_) {}

    // 5. Force navigation to login screen
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            context.rs(24, min: 18, max: 28),
          ),
        ),
        title: const Text("تسجيل الخروج"),
        content: const Text("هل أنت متأكد أنك تريد تسجيل الخروج؟"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("إلغاء"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              "خروج",
              style: TextStyle(
                color: Theme.of(dialogContext).colorScheme.brightness ==
                        Brightness.dark
                    ? AppColors.danger
                    : Colors.red.shade700,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    await _logout();
  }

  Future<void> _openEditProfile() async {
    final me = context.read<ProfileController>().me;
    if (me == null) return;
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          api: widget.api,
          token: widget.token,
          initial: me,
        ),
      ),
    );
    if (updated == "deleted") {
      // Account was deleted inside the edit screen → clear session and exit
      if (!mounted) return;
      await _resetSessionAndRedirect();
      return;
    }
    if (updated == true) {
      if (!mounted) return;
      await context.read<ProfileController>().refresh(
        token: widget.token,
        api: widget.api,
      );
    }
  }

  Widget _headerActionButton({
    required IconData icon,
    required Color color,
    required Color background,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: CircleBorder(
          side: BorderSide(color: color.withAlpha(40)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: context.rs(42, min: 36, max: 46),
            height: context.rs(42, min: 36, max: 46),
            child: Icon(
              icon,
              color: color,
              size: context.rs(21, min: 18, max: 23),
            ),
          ),
        ),
      ),
    );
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
        color: isDark ? AppColors.cardBg.withOpacity(AppColors.cardOpacity) : colorScheme.surface,
        gradient: isDark ? AppGradients.cardGradient : null,
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(12)),
        boxShadow: isDark ? AppShadows.cardShadow : [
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
                  ? (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(10)
                  : accent.withAlpha(isDark ? 35 : 20),
            ),
            child: Icon(
              icon,
              color: isEmpty ? (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(120) : accent,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(160),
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
                        color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(100),
                      ),
                      SizedBox(width: context.rs(6, min: 4, max: 6)),
                      Expanded(
                        child: Text(
                          emptyLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(120),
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
                      color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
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

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileController>();
    final me = profileState.me;

    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final horizontalPadding = context.rs(18, min: 12, max: 18);
    final avatarOuterSize = context.rs(126, min: 90, max: 126);
    final avatarInnerSize = context.rs(110, min: 78, max: 110);
    final avatarGlow = context.rs(22, min: 10, max: 22);
    final statusSize = context.rs(24, min: 16, max: 24);
    final nameFontSize = context.sp(23, min: 20, max: 23);

    Widget content;
    if (profileState.loading && me == null) {
      content = Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    } else if (profileState.error != null || me == null) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off, size: 56, color: colorScheme.onSurface.withAlpha(179)),
            const SizedBox(height: 10),
            Text(
              profileState.error ?? "Unexpected error",
              style: TextStyle(color: colorScheme.onSurface.withAlpha(204)),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () => context.read<ProfileController>().refresh(
                token: widget.token,
                api: widget.api,
              ),
              child: const Text("Retry"),
            ),
          ],
        ),
      );
    } else {
      final name = (me["full_name"] ?? "User").toString();
      final uni = (me["university_id"] ?? "-").toString();
      final phone = (me["phone"] ?? "-").toString().trim();
      final email = (me["email"] ?? "-").toString().trim();
      final bio = (me["bio"] ?? "-").toString().trim();
      final avatarUrl = _resolveAvatar(me["avatar"]);
      final isOwner = (me["is_owner"] == true) || uni == "20266197";

      content = ListView(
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
                        color:
                            (isOwner
                                    ? AppColors.gold
                                    : AppColors.primaryBlue)
                                .withAlpha(isDark ? 160 : 60),
                        blurRadius: avatarGlow,
                        spreadRadius: isOwner ? 3 : 2,
                      ),
                    ],
                  ),
                  child: Center(
                    child: UserAvatar(
                      imageUrl: avatarUrl,
                      size: avatarInnerSize,
                      initials: name.isEmpty ? "?" : name[0],
                      backgroundColor: isDark ? AppColors.cardBg : colorScheme.surface,
                      borderColor: isOwner ? AppColors.gold : AppColors.primaryBlue,
                      borderWidth: context.rs(3, min: 2, max: 3),
                      iconSize: context.rs(42, min: 28, max: 42),
                    ),
                  ),
                ),
                if (isOwner)
                  Positioned(
                    left: context.rs(2, min: 0, max: 2),
                    top: context.rs(4, min: 2, max: 4),
                    child: Container(
                      width: context.rs(30, min: 22, max: 30),
                      height: context.rs(30, min: 22, max: 30),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFF1A8), AppColors.gold],
                        ),
                        border: Border.all(
                          color: const Color(0xFF352300),
                          width: context.rs(1.2, min: 1, max: 1.2),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withAlpha(150),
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
                        Icons.workspace_premium_rounded,
                        color: const Color(0xFF5A3B00),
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
                      color: AppColors.success,
                      border: Border.all(
                        color: isDark ? AppColors.cardBg : colorScheme.surface,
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
                maxWidth: MediaQuery.sizeOf(context).width - (horizontalPadding * 2),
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
          if (isOwner) ...[
            SizedBox(height: context.rs(8, min: 5, max: 8)),
            Center(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.rs(12, min: 9, max: 12),
                  vertical: context.rs(6, min: 4, max: 6),
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    context.rs(999, min: 999, max: 999),
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3A2A02), Color(0xFF8F6A14)],
                  ),
                  border: Border.all(
                    color: const Color(0xFFFFD67A).withAlpha(170),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFC64D).withAlpha(70),
                      blurRadius: context.rs(14, min: 8, max: 14),
                      spreadRadius: context.rs(0.8, min: 0.4, max: 0.8),
                    ),
                  ],
                ),
                child: Row(

                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: const Color(0xFFFFE9A8),
                      size: context.rs(14, min: 11, max: 14),
                    ),
                    SizedBox(width: context.rs(6, min: 4, max: 6)),
                    Text(
                      "مالك التطبيق",
                      style: TextStyle(
                        color: const Color(0xFFFFF3CB),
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

            icon: Icons.offline_bolt_outlined,
            accent: const Color(0xFF1B77B3),
            title: "البايو",
            value: bio,
            emptyLabel: "Add a short bio",
          ),
          _infoCard(
            icon: Icons.class_outlined,
            accent: const Color(0xFF7B5CFF),
            title: "الفرقة الدراسية",
            value: me["study_year"] != null && me["study_group"] != null
                ? "الفرقة ${me["study_year"]} - Group ${me["study_group"]}"
                : "الفرقة 1 - Group A",
            emptyLabel: "Not set",
          ),
          _infoCard(
            icon: Icons.phone_android_rounded,
            accent: const Color(0xFF6B2EE5),
            title: "الهاتف",
            value: phone,
            emptyLabel: "No mobile number",
          ),
          _infoCard(
            icon: Icons.email_outlined,
            accent: const Color(0xA971FF4A),
            title: "الاميل",
            value: email,
            emptyLabel: "No email address",
          ),
          _infoCard(
            icon: Icons.alternate_email_rounded,
            accent: const Color(0xFFEA6839),
            title: "اسم المستخدم",
            value: uni,
          ),
          SizedBox(height: context.rs(28, min: 20, max: 32)),
        ],
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "الملف الشخصي",
          style: TextStyle(color: colorScheme.onSurface, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: colorScheme.onSurface,
        automaticallyImplyLeading: false,
        leading: Padding(
          padding: EdgeInsets.only(left: context.rs(8, min: 4, max: 12)),
          child: Center(
            child: _headerActionButton(
              icon: Icons.edit_outlined,
              color: colorScheme.primary,
              background: isDark
                  ? AppColors.componentNavy
                  : colorScheme.surface.withAlpha(200),
              tooltip: "تعديل الملف الشخصي",
              onTap: () {
                HapticFeedback.lightImpact();
                _openEditProfile();
              },
            ),
          ),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: context.rs(8, min: 4, max: 12)),
            child: Center(
              child: _headerActionButton(
                icon: Icons.logout_rounded,
                color: isDark ? AppColors.danger : Colors.red.shade700,
                background: isDark
                    ? const Color(0xFF2A0F15).withAlpha(160)
                    : Colors.red.shade50.withAlpha(160),
                tooltip: "تسجيل الخروج",
                onTap: () {
                  HapticFeedback.lightImpact();
                  _confirmLogout();
                },
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: content,
          ),
        ],
      ),
    );
  }
}
