import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import 'package:bis_alazhar/app/widgets/user_avatar.dart';
import 'package:bis_alazhar/core/utils/input_validators.dart';
import '../../api/endpoints.dart';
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

  bool saving = false;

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

  Future<CroppedFile?> _cropAvatar(String sourcePath) async {
    return await ImageCropper().cropImage(
      sourcePath: sourcePath,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 90,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: "\u0642\u0635 \u0627\u0644\u0635\u0648\u0631\u0629",
          toolbarColor: const Color(0xFF122342),
          toolbarWidgetColor: Colors.white,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(
          title: "\u0642\u0635 \u0627\u0644\u0635\u0648\u0631\u0629",
          aspectRatioLockEnabled: true,
        ),
        WebUiSettings(
          context: context,
          presentStyle: WebPresentStyle.dialog,
          size: const CropperSize(width: 420, height: 520),
        ),
      ],
    );
  }

  String _fileNameFromPath(String path) {
    final normalized = path.replaceAll("\\", "/");
    final name = normalized.split("/").last.trim();
    return name.isEmpty ? "avatar.jpg" : name;
  }

  Future<void> _pickAvatar() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1024,
    );
    if (file == null) return;

    final cropped = await _cropAvatar(file.path);
    if (cropped == null) return;

    setState(() => _uploadingAvatar = true);
    try {
      String? avatar;
      if (kIsWeb) {
        final bytes = await cropped.readAsBytes();
        avatar = await widget.api.uploadAvatar(
          token: widget.token,
          bytes: bytes,
          fileName: _fileNameFromPath(cropped.path),
        );
      } else {
        avatar = await widget.api.uploadAvatar(
          token: widget.token,
          filePath: cropped.path,
        );
      }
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
          backgroundColor: const Color(0xFF122342),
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
      );
      if (!mounted) return;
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
          backgroundColor: const Color(0xFF122342),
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
          backgroundColor: const Color(0xFF122342),
        ),
      );
    } finally {
      if (mounted) setState(() => saving = false);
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
                padding: const EdgeInsets.all(16),
                children: [
                  const SizedBox(height: kToolbarHeight),
                  Center(
                    child: Column(
                      children: [
                        UserAvatar(
                          imageUrl: _avatarUrl,
                          size: 88,
                          backgroundColor: colorScheme.primary.withAlpha(isDark ? 40 : 20),
                          initialsColor: colorScheme.primary,
                          fallbackIcon: Icons.person_outline,
                          iconSize: 40,
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 38,
                          child: OutlinedButton.icon(
                            onPressed: _uploadingAvatar ? null : _pickAvatar,
                            icon: _uploadingAvatar
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.primary,
                                    ),
                                  )
                                : const Icon(
                                    Icons.photo_camera_outlined,
                                    size: 18,
                                  ),
                            label: const Text(
                              "\u062a\u063a\u064a\u064a\u0631 \u0627\u0644\u0635\u0648\u0631\u0629",
                            ),
                          ),
                        ),
                        if (_avatarUrl != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 34,
                            child: TextButton.icon(
                              onPressed: saving || _uploadingAvatar
                                  ? null
                                  : _removeAvatar,
                              icon: const Icon(Icons.delete_outline, size: 18),
                              label: const Text("Remove photo"),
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
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 26 : 12)),
                      boxShadow: isDark ? [] : [
                        BoxShadow(
                          color: Colors.black.withAlpha(15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(24.0),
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
                    height: 52,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: FilledButton(
                        onPressed: saving ? null : save,
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
