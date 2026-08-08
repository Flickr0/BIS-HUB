import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import 'package:bis_alazhar/app/widgets/user_avatar.dart';
import 'package:bis_alazhar/app/theme_tokens.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
import 'package:bis_alazhar/core/utils/input_validators.dart';
import 'package:bis_alazhar/core/utils/avatar_cropper_screen.dart';
import '../../api/endpoints.dart';
import 'package:bis_alazhar/core/storage/token_storage.dart';
import 'profile_api.dart';

class EditProfileScreen extends StatefulWidget {
  final ProfileApi api;
  final String token;
  final Map<String, dynamic> initial;

  const EditProfileScreen({
    super.key,
    required this.api,
    required this.token,
    required this.initial,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController nameC;
  late final TextEditingController phoneC;
  late final TextEditingController emailC;
  late final TextEditingController bioC;
  late final TextEditingController whatsappC;
  late final TextEditingController facebookC;
  late final TextEditingController instagramC;
  late final TextEditingController linkedinC;
  late final TextEditingController xC;
  final ImagePicker _picker = ImagePicker();
  String? _avatarUrl;
  bool _uploadingAvatar = false;
  bool _avatarMarkedForRemoval = false;
  bool _hidePrivateInfo = false;
  int? _studyYear;
  String? _studyGroup;

  bool saving = false;
  bool _deletingAccount = false;

  String _extractApiError(dynamic data) {
    if (data is Map<String, dynamic>) {
      final detail = data["detail"];
      if (detail is String && detail.trim().isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic>) {
          final msg = first["msg"]?.toString();
          if (msg != null && msg.trim().isNotEmpty) return msg;
        }
        return detail.first.toString();
      }
      return data.toString();
    }
    return data?.toString() ?? "Unknown error";
  }

  bool _toBool(dynamic raw) {
    if (raw == null) return false;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    return s == "1" || s == "true" || s == "yes";
  }

  @override
  void initState() {
    super.initState();
    nameC = TextEditingController(text: widget.initial["full_name"] ?? "");
    phoneC = TextEditingController(text: widget.initial["phone"] ?? "");
    emailC = TextEditingController(text: widget.initial["email"] ?? "");
    bioC = TextEditingController(text: widget.initial["bio"] ?? "");
    whatsappC = TextEditingController(
      text: widget.initial["whatsapp_link"] ?? "",
    );
    facebookC = TextEditingController(
      text: widget.initial["facebook_link"] ?? "",
    );
    instagramC = TextEditingController(
      text: widget.initial["instagram_link"] ?? "",
    );
    linkedinC = TextEditingController(
      text: widget.initial["linkedin_link"] ?? "",
    );
    xC = TextEditingController(text: widget.initial["x_link"] ?? "");
    _hidePrivateInfo = _toBool(widget.initial["hide_private_info"]);
    _avatarUrl = _resolveAvatar(widget.initial["avatar"]);
    _studyYear = widget.initial["study_year"] is int
        ? widget.initial["study_year"] as int
        : 1;
    _studyGroup = (widget.initial["study_group"]?.toString() ?? "A").trim().toUpperCase();
  }

  @override
  void dispose() {
    nameC.dispose();
    phoneC.dispose();
    emailC.dispose();
    bioC.dispose();
    whatsappC.dispose();
    facebookC.dispose();
    instagramC.dispose();
    linkedinC.dispose();
    xC.dispose();
    super.dispose();
  }

  String? _resolveAvatar(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s == "male" || s == "female") return null;
    if (s.startsWith("http")) return s;
    return "${Endpoints.baseUrl}$s";
  }

  Future<Uint8List?> _cropAvatar(Uint8List imageBytes) async {
    return AvatarCropperScreen.crop(context, imageBytes: imageBytes);
  }

  Future<void> _pickAvatar() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1024,
    );
    if (file == null) return;

    // Read image bytes (works on both web and mobile)
    final bytes = await file.readAsBytes();
    final cropped = await _cropAvatar(bytes);
    if (cropped == null) return;

    setState(() => _uploadingAvatar = true);
    try {
      String? avatar;
      avatar = await widget.api.uploadAvatar(
        token: widget.token,
        bytes: cropped,
        fileName: 'avatar.png',
      );
      if (!mounted) return;
      setState(() {
        _avatarUrl = _resolveAvatar(avatar);
        _avatarMarkedForRemoval = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "\u062d\u0635\u0644 \u062e\u0637\u0623: $e",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  void _removeAvatar() {
    setState(() {
      _avatarUrl = null;
      _avatarMarkedForRemoval = true;
    });
  }

  void _onHidePrivateChanged(bool value) {
    if (_hidePrivateInfo == value) return;
    setState(() {
      _hidePrivateInfo = value;
    });
  }

  Future<void> save() async {
    if (!_formKey.currentState!.validate()) return;
    final fullName = nameC.text.trim();
    final hidePrivate = _hidePrivateInfo;
    final phone = phoneC.text.trim();
    final email = emailC.text.trim();
    final bio = bioC.text.trim();
    final whatsapp = whatsappC.text.trim();
    final facebook = facebookC.text.trim();
    final instagram = instagramC.text.trim();
    final linkedin = linkedinC.text.trim();
    final xLink = xC.text.trim();
    setState(() => saving = true);
    try {
      await widget.api.updatePublicProfile(
        token: widget.token,
        fullName: fullName.isEmpty ? null : fullName,
        phone: phone,
        email: email,
        avatar: _avatarMarkedForRemoval ? "" : null,
        bio: bio,
        whatsappLink: whatsapp,
        facebookLink: facebook,
        instagramLink: instagram,
        linkedinLink: linkedin,
        xLink: xLink,
        hidePrivateInfo: hidePrivate,
        studyYear: _studyYear,
        studyGroup: _studyGroup,
      );
      if (!mounted) return;
      if (_studyYear != null) {
        await TokenStorage.saveStudyYear(_studyYear!);
      }
      if (_studyGroup != null && _studyGroup!.trim().isNotEmpty) {
        await TokenStorage.saveStudyGroup(_studyGroup!.trim().toUpperCase());
      }
      Navigator.pop(context, true);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = _extractApiError(e.response?.data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "\u0641\u0634\u0644 \u0627\u0644\u062a\u0639\u062f\u064a\u0644: $msg",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "\u062d\u0635\u0644 \u062e\u0637\u0623: $e",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final colorScheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            context.rs(24, min: 18, max: 28),
          ),
        ),
        title: Text(
          "حذف الحساب",
          style: TextStyle(
            color: colorScheme.brightness == Brightness.dark
                ? AppColors.danger
                : Colors.red.shade700,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          "هل أنت متأكد؟ سيتم حذف حسابك نهائياً مع جميع بياناتك "
          "(منشوراتك، تعليقاتك، طلباتك وإشعاراتك) ولا يمكن التراجع عن هذا الإجراء.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("إلغاء"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              "حذف نهائي",
              style: TextStyle(
                color: colorScheme.brightness == Brightness.dark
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

    setState(() => _deletingAccount = true);
    try {
      await widget.api.deleteAccount(token: widget.token);
      if (!mounted) return;
      // "deleted" marker → profile screen clears session and redirects to login
      Navigator.pop(context, "deleted");
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "فشل حذف الحساب: $e",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: colorScheme.surface,
        ),
      );
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    InputDecoration _inputDecoration(String label, {IconData? icon}) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: colorScheme.onSurface.withAlpha(200), fontWeight: FontWeight.w600),
        prefixIcon: icon == null
            ? null
            : Icon(icon, color: colorScheme.primary.withAlpha(180)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(isDark ? 20 : 15)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(isDark ? 20 : 15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        filled: true,
        fillColor: isDark ? colorScheme.surface : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("\u062a\u0639\u062f\u064a\u0644 \u0627\u0644\u0628\u064a\u0627\u0646\u0627\u062a"),
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
                children: [
                  SizedBox(height: context.rs(kToolbarHeight - 10, min: 40, max: 60)),
                  Center(
                    child: Column(
                      children: [
                        UserAvatar(
                          imageUrl: _avatarUrl,
                          size: context.rs(88, min: 72, max: 100),
                          backgroundColor: colorScheme.primary.withAlpha(isDark ? 40 : 20),
                          initialsColor: colorScheme.primary,
                          fallbackIcon: Icons.person_outline,
                          iconSize: context.rs(40, min: 32, max: 44),
                        ),
                        SizedBox(height: context.rs(10, min: 8, max: 12)),
                        SizedBox(
                          height: context.rs(38, min: 34, max: 42),
                          child: OutlinedButton.icon(
                            onPressed: _uploadingAvatar ? null : _pickAvatar,
                            icon: _uploadingAvatar
                                ? SizedBox(
                                    width: context.rs(16, min: 14, max: 18),
                                    height: context.rs(16, min: 14, max: 18),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.primary,
                                    ),
                                  )
                                : Icon(
                                    Icons.photo_camera_outlined,
                                    size: context.rs(18, min: 16, max: 20),
                                  ),
                            label: Text(
                              "\u062a\u063a\u064a\u064a\u0631 \u0627\u0644\u0635\u0648\u0631\u0629",
                              style: TextStyle(fontSize: context.sp(13, min: 11, max: 14)),
                            ),
                          ),
                        ),
                        if (_avatarUrl != null) ...[
                          SizedBox(height: context.rs(8, min: 6, max: 10)),
                          SizedBox(
                            height: context.rs(34, min: 30, max: 38),
                            child: TextButton.icon(
                              onPressed: saving || _uploadingAvatar
                                  ? null
                                  : _removeAvatar,
                              icon: Icon(Icons.delete_outline, size: context.rs(18, min: 16, max: 20)),
                              label: Text(
                                "Remove photo",
                                style: TextStyle(fontSize: context.sp(13, min: 11, max: 14)),
                              ),
                              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.cardBg.withOpacity(AppColors.cardOpacity) : colorScheme.surface,
                      borderRadius: BorderRadius.circular(context.rs(AppRadius.card, min: 20, max: 34)),
                      border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(12)),
                      gradient: isDark ? AppGradients.cardGradient : null,
                      boxShadow: isDark ? AppShadows.cardShadow : [
                        BoxShadow(
                          color: Colors.black.withAlpha(15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(context.rs(20, min: 16, max: 20)),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: nameC,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              InputValidators.nameCharsRegex,
                            ),
                            LengthLimitingTextInputFormatter(60),
                          ],
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("\u0627\u0644\u0627\u0633\u0645", icon: Icons.person_outline),
                          validator: InputValidators.fullName,
                        ),
                        const SizedBox(height: 12),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _hidePrivateInfo,
                          onChanged: _onHidePrivateChanged,
                          activeColor: colorScheme.primary,
                          title: Text(
                            "\u0625\u062e\u0641\u0627\u0621 \u0628\u064a\u0627\u0646\u0627\u062a\u064a \u0639\u0646 \u0627\u0644\u0622\u062e\u0631\u064a\u0646",
                            style: TextStyle(color: colorScheme.onSurface),
                          ),
                          subtitle: Text(
                            "\u0647\u064a\u0638\u0647\u0631 \u0641\u0642\u0637 \u0627\u0644\u0627\u0633\u0645 \u0648\u0627\u0644\u0628\u0627\u064a\u0648 \u0648\u0627\u0644\u0635\u0648\u0631\u0629",
                            style: TextStyle(color: colorScheme.onSurface.withAlpha(160)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: phoneC,
                          enabled: !_hidePrivateInfo,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r"[0-9+]"),
                            ),
                            LengthLimitingTextInputFormatter(15),
                          ],
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("\u0631\u0642\u0645 \u0627\u0644\u0645\u0648\u0628\u0627\u064a\u0644", icon: Icons.phone_android_rounded),
                          validator: InputValidators.phoneOptional,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: emailC,
                          enabled: !_hidePrivateInfo,
                          keyboardType: TextInputType.emailAddress,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(120),
                          ],
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("\u0627\u0644\u0625\u064a\u0645\u064a\u0644", icon: Icons.email_outlined),
                          validator: InputValidators.emailOptional,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: bioC,
                          style: TextStyle(color: colorScheme.onSurface),
                          maxLines: 2,
                          maxLength: 500,
                          decoration: _inputDecoration("Bio", icon: Icons.description_outlined),
                          validator: InputValidators.bioOptional,
                        ),
                        const SizedBox(height: 12),
                        // 🆕 الفرقة الدراسية
                        DropdownButtonFormField<int>(
                          value: _studyYear ?? 1,
                          decoration: _inputDecoration(
                            "الفرقة الدراسية",
                            icon: Icons.class_outlined,
                          ),
                          dropdownColor: colorScheme.surface,
                          iconEnabledColor: colorScheme.onSurface,
                          style: TextStyle(color: colorScheme.onSurface),
                          items: [1, 2, 3, 4]
                              .map(
                                (year) => DropdownMenuItem<int>(
                                  value: year,
                                  child: Text(
                                    "الفرقة $year",
                                    style: TextStyle(color: colorScheme.onSurface),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _studyYear = v!),
                        ),
                        const SizedBox(height: 12),
                        // 🆕 الشعبة (Group)
                        DropdownButtonFormField<String>(
                          value: _studyGroup ?? "A",
                          decoration: _inputDecoration(
                            "الشعبة (Group)",
                            icon: Icons.group_outlined,
                          ),
                          dropdownColor: colorScheme.surface,
                          iconEnabledColor: colorScheme.onSurface,
                          style: TextStyle(color: colorScheme.onSurface),
                          items: ["A", "B", "C", "D"]
                              .map(
                                (g) => DropdownMenuItem<String>(
                                  value: g,
                                  child: Text(
                                    "Group $g",
                                    style: TextStyle(color: colorScheme.onSurface),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _studyGroup = v!),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: whatsappC,
                          enabled: !_hidePrivateInfo,
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("WhatsApp Link", icon: Icons.chat_outlined),
                          validator: (value) =>
                              InputValidators.socialLinkOptional(
                                value,
                                label: "WhatsApp",
                                allowPhone: true,
                              ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: facebookC,
                          enabled: !_hidePrivateInfo,
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("Facebook Link", icon: Icons.facebook_outlined),
                          validator: (value) =>
                              InputValidators.socialLinkOptional(
                                value,
                                label: "Facebook",
                              ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: instagramC,
                          enabled: !_hidePrivateInfo,
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("Instagram Link", icon: Icons.camera_alt_outlined),
                          validator: (value) =>
                              InputValidators.socialLinkOptional(
                                value,
                                label: "Instagram",
                                allowUsername: true,
                              ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: linkedinC,
                          enabled: !_hidePrivateInfo,
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("LinkedIn Link", icon: Icons.work_outline),
                          validator: (value) =>
                              InputValidators.socialLinkOptional(
                                value,
                                label: "LinkedIn",
                              ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: xC,
                          enabled: !_hidePrivateInfo,
                          style: TextStyle(color: colorScheme.onSurface),
                          decoration: _inputDecoration("X / Twitter Link", icon: Icons.alternate_email_rounded),
                          validator: (value) =>
                              InputValidators.socialLinkOptional(
                                value,
                                label: "X",
                                allowUsername: true,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: context.rs(48, min: 44, max: 52),
                      child: FilledButton(
                        onPressed: saving ? null : save,
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(context.rs(AppRadius.button, min: 14, max: 18)),
                          ),
                        ),
                        child: saving
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                "\u062d\u0641\u0638 \u0627\u0644\u062a\u0639\u062f\u064a\u0644\u0627\u062a",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    if (widget.initial["is_owner"] != true) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: context.rs(48, min: 44, max: 52),
                        child: OutlinedButton.icon(
                          onPressed: saving || _deletingAccount
                              ? null
                              : _confirmDeleteAccount,
                          icon: _deletingAccount
                              ? SizedBox(
                                  width: context.rs(18, min: 16, max: 20),
                                  height: context.rs(18, min: 16, max: 20),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.redAccent,
                                  ),
                                )
                              : const Icon(Icons.delete_forever_rounded),
                          label: Text(
                            _deletingAccount
                                ? "جارٍ الحذف..."
                                : "حذف الحساب نهائياً",
                            style: TextStyle(
                              fontSize: context.sp(14, min: 12, max: 15),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: BorderSide(
                              color: Colors.redAccent.withAlpha(140),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                context.rs(AppRadius.button, min: 14, max: 18),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
