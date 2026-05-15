import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:image_cropper/image_cropper.dart";
import "package:image_picker/image_picker.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/api/api_client.dart";
import "package:bis_alazhar/core/utils/input_validators.dart";
import "../profile/profile_api.dart";
import "auth_api.dart";

class _CollegeOption {
  const _CollegeOption({required this.value, required this.label});

  final String value;
  final String label;
}

/* const List<_CollegeOption> _collegeOptions = [
  _CollegeOption(value: "bis_cairo_boys", label: " القاهرة بنين"),
  _CollegeOption(value: "bis_cairo_girls", label: " القاهرة بنات"),
  _CollegeOption(value: "bis_assiut_girls", label: " اسيوط بنات"),
  _CollegeOption(value: "bis_tafahna_girls", label: " تفهنا بنات"),
];
*/

const List<_CollegeOption> _collegeOptionsFixed = [
  _CollegeOption(
    value: "bis_cairo_boys",
    label: "BIS \u0627\u0644\u0642\u0627\u0647\u0631\u0629 \u0628\u0646\u064a\u0646",
  ),
  _CollegeOption(
    value: "bis_cairo_girls",
    label: "BIS \u0627\u0644\u0642\u0627\u0647\u0631\u0629 \u0628\u0646\u0627\u062a",
  ),
  _CollegeOption(
    value: "bis_assiut_girls",
    label: "BIS \u0623\u0633\u064a\u0648\u0637 \u0628\u0646\u0627\u062a",
  ),
  _CollegeOption(
    value: "bis_tafahna_girls",
    label: "BIS \u062a\u0641\u0647\u0646\u0627 \u0628\u0646\u0627\u062a",
  ),
];

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  static final RegExp _arabicRegex = RegExp(r"[\u0600-\u06FF]");

  TextEditingController? _usernameController;
  TextEditingController? _nameController;
  TextEditingController? _passController;
  TextEditingController? _emailController;
  TextEditingController? _mobileController;

  final ImagePicker _picker = ImagePicker();
  Uint8List? _avatarBytes;
  String? _avatarFileName;

  bool _loading = false;
  bool _obscure = true;
  String _avatar = "male";
  String? _college;
  bool _usernameEditedManually = false;
  bool _nameHasArabic = false;
  bool _usernameHasArabic = false;
  bool _nameIsNotTwoPart = false;
  bool _showContactVisibilityNotice = false;
  bool _hidePrivateInfo = false;

  TextEditingController get _usernameC =>
      _usernameController ??= TextEditingController();
  TextEditingController get _nameC =>
      _nameController ??= TextEditingController();
  TextEditingController get _passC =>
      _passController ??= TextEditingController();
  TextEditingController get _emailC =>
      _emailController ??= TextEditingController();
  TextEditingController get _mobileC =>
      _mobileController ??= TextEditingController();

  void _showSnack(String msg, {bool isError = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: isError ? Colors.white : colorScheme.onPrimary)),
        backgroundColor: isError ? Colors.redAccent : colorScheme.primary,
      ),
    );
  }

  String _suggestUsernameFromName(String rawName) {
    final lowered = rawName.trim().toLowerCase();
    final withUnderscores = lowered.replaceAll(RegExp(r"\s+"), "_");
    final sanitized = withUnderscores.replaceAll(
      RegExp(r"[^A-Za-z0-9_.\u0600-\u06FF]"),
      "",
    );
    final compact = sanitized.replaceAll(RegExp(r"_+"), "_");
    final trimmed = compact.replaceAll(RegExp(r"^[_.]+|[_.]+$"), "");
    if (trimmed.isEmpty) return "";
    if (trimmed.length <= 30) return trimmed;
    return trimmed.substring(0, 30);
  }

  void _onNameChanged(String value) {
    final words = value
        .trim()
        .split(RegExp(r"\s+"))
        .where((word) => word.trim().isNotEmpty)
        .toList();
    final isNotTwoPart = value.trim().isNotEmpty && words.length < 2;

    final hasArabic = _arabicRegex.hasMatch(value);
    if (hasArabic != _nameHasArabic || isNotTwoPart != _nameIsNotTwoPart) {
      setState(() {
        _nameHasArabic = hasArabic;
        _nameIsNotTwoPart = isNotTwoPart;
      });
    }

    final currentUsername = _usernameC.text.trim();
    if (_usernameEditedManually && currentUsername.isNotEmpty) return;
    final suggestion = _suggestUsernameFromName(value);
    if (suggestion.isEmpty || suggestion == currentUsername) return;
    _usernameC.value = TextEditingValue(
      text: suggestion,
      selection: TextSelection.collapsed(offset: suggestion.length),
    );
  }

  void _onUsernameChanged(String value) {
    final hasArabic = _arabicRegex.hasMatch(value);
    if (hasArabic != _usernameHasArabic) {
      setState(() => _usernameHasArabic = hasArabic);
    }

    final suggestion = _suggestUsernameFromName(_nameC.text);
    final trimmed = value.trim();
    _usernameEditedManually = trimmed.isNotEmpty && trimmed != suggestion;
  }

  void _onContactFieldChanged() {
    if (_hidePrivateInfo) {
      if (_showContactVisibilityNotice) {
        setState(() => _showContactVisibilityNotice = false);
      }
      return;
    }
    final hasContact =
        _emailC.text.trim().isNotEmpty || _mobileC.text.trim().isNotEmpty;
    if (hasContact != _showContactVisibilityNotice) {
      setState(() => _showContactVisibilityNotice = hasContact);
    }
  }

  void _onHidePrivateChanged(bool value) {
    if (_hidePrivateInfo == value) return;
    setState(() {
      _hidePrivateInfo = value;
      if (value) {
        _showContactVisibilityNotice = false;
      }
    });
  }

  /*
  String _extractRegisterErrorMessage(Object? responseData) {
    if (responseData is Map<String, dynamic>) {
      final detail = responseData["detail"];
      if (detail is Map<String, dynamic>) {
        final msg = detail["message"]?.toString().trim();
        if (msg != null && msg.isNotEmpty) return msg;
      }
      final direct = detail?.toString().trim();
      if (direct != null && direct.isNotEmpty) return direct;
    }
    return "فشلت عملية التسجيل";
  }

  }
  */

  String _extractRegisterErrorMessageSafe(Object? responseData) {
    if (responseData is Map<String, dynamic>) {
      final detail = responseData["detail"];
      if (detail is Map<String, dynamic>) {
        final msg = detail["message"]?.toString().trim();
        if (msg != null && msg.isNotEmpty) return msg;
      }
      final direct = detail?.toString().trim();
      if (direct != null && direct.isNotEmpty) return direct;
    }
    return "\u0641\u0634\u0644\u062a \u0639\u0645\u0644\u064a\u0629 \u0627\u0644\u062a\u0633\u062c\u064a\u0644";
  }

  List<String> _extractSuggestedUsernames(Object? responseData) {
    if (responseData is! Map<String, dynamic>) return const [];
    final detail = responseData["detail"];
    final rawList = detail is Map<String, dynamic>
        ? detail["suggested_usernames"]
        : responseData["suggested_usernames"];
    if (rawList is! List) return const [];
    return rawList
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .take(5)
        .toList();
  }

  /*
  Future<void> _showUsernameSuggestions(List<String> suggestions) async {
    if (!mounted || suggestions.isEmpty) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF122342),
        title: const Text(
          "اقتراحات اسم المستخدم",
          style: TextStyle(color: Colors.white),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width - 48,
          ),
          child: ListView(
            shrinkWrap: true,
            children: suggestions
                .map(
                  (name) => ListTile(
                    title: Text(
                      name,
                      style: const TextStyle(color: Colors.white),
                    ),
                    trailing: const Icon(
                      Icons.north_west,
                      color: Colors.white70,
                    ),
                    onTap: () => Navigator.pop(context, name),
                  ),
                )
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إغلاق"),
          ),
        ],
      ),
    );

    if (selected == null || selected.isEmpty) return;
    setState(() {
      _usernameC.text = selected;
      _usernameC.selection = TextSelection.collapsed(offset: selected.length);
      _usernameEditedManually = true;
    });
    _showSnack("تم اختيار اسم مستخدم مقترح");
  }

  */
  Future<void> _showUsernameSuggestionsSafe(List<String> suggestions) async {
    if (!mounted || suggestions.isEmpty) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF122342),
        title: const Text(
          "\u0627\u0642\u062a\u0631\u0627\u062d\u0627\u062a \u0627\u0633\u0645 \u0627\u0644\u0645\u0633\u062a\u062e\u062f\u0645",
          style: TextStyle(color: Colors.white),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width - 48,
          ),
          child: ListView(
            shrinkWrap: true,
            children: suggestions
                .map(
                  (name) => ListTile(
                    title: Text(
                      name,
                      style: const TextStyle(color: Colors.white),
                    ),
                    trailing: const Icon(
                      Icons.north_west,
                      color: Colors.white70,
                    ),
                    onTap: () => Navigator.pop(context, name),
                  ),
                )
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("\u0625\u063a\u0644\u0627\u0642"),
          ),
        ],
      ),
    );

    if (selected == null || selected.isEmpty) return;
    setState(() {
      _usernameC.text = selected;
      _usernameC.selection = TextSelection.collapsed(offset: selected.length);
      _usernameEditedManually = true;
    });
    _showSnack(
      "\u062a\u0645 \u0627\u062e\u062a\u064a\u0627\u0631 \u0627\u0633\u0645 \u0645\u0633\u062a\u062e\u062f\u0645 \u0645\u0642\u062a\u0631\u062d",
    );
  }

  /*
  Future<CroppedFile?> _cropAvatar(String sourcePath) async {
    return await ImageCropper().cropImage(
      sourcePath: sourcePath,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 90,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: "قص الصورة",
          toolbarColor: const Color(0xFF122342),
          toolbarWidgetColor: Colors.white,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(title: "قص الصورة", aspectRatioLockEnabled: true),
        WebUiSettings(
          context: context,
          presentStyle: WebPresentStyle.dialog,
          size: const CropperSize(width: 420, height: 520),
        ),
      ],
    );
  }

  */
  Future<CroppedFile?> _cropAvatarSafe(String sourcePath) async {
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

    final cropped = await _cropAvatarSafe(file.path);
    if (cropped == null) return;

    final bytes = await cropped.readAsBytes();
    setState(() {
      _avatarBytes = bytes;
      _avatarFileName = _fileNameFromPath(cropped.path);
    });
  }

  /*
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.lightImpact();
    setState(() => _loading = true);

    try {
      await AuthApi.register(
        universityId: _usernameC.text.trim(),
        college: _college!,
        name: _nameC.text.trim(),
        avatar: _avatar,
        password: _passC.text,
        email: _emailC.text.trim(),
        phone: _mobileC.text.trim(),
        hidePrivateInfo: _hidePrivateInfo,
      );

      if (_avatarBytes != null) {
        try {
          final login = await AuthApi.login(
            universityId: _usernameC.text.trim(),
            password: _passC.text,
          );
          final token = login["access_token"]?.toString();
          if (token != null && token.isNotEmpty) {
            final api = ProfileApi(ApiClient.dio);
            await api.uploadAvatar(
              token: token,
              bytes: _avatarBytes,
              fileName: _avatarFileName ?? "avatar.jpg",
            );
          }
        } catch (_) {
          _showSnack("تم التسجيل لكن فشل رفع الصورة.", isError: true);
        }
      }

      _showSnack("تم إنشاء الحساب بنجاح. يمكنك الآن تسجيل الدخول.");
      await Future.delayed(const Duration(seconds: 2));

      if (mounted) {
        Navigator.pop(context, {
          "username": _usernameC.text.trim(),
          "password": _passC.text,
        });
      }
    } on DioException catch (e) {
      final msg = _extractRegisterErrorMessageSafe(e.response?.data);
      final suggestions = _extractSuggestedUsernames(e.response?.data);
      _showSnack(msg, isError: true);
      if (suggestions.isNotEmpty) {
        await _showUsernameSuggestions(suggestions);
      }
    } catch (e) {
      _showSnack("حدث خطأ: $e", isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  */
  Future<void> _registerSafe() async {
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.lightImpact();
    setState(() => _loading = true);

    try {
      await AuthApi.register(
        universityId: _usernameC.text.trim(),
        college: _college!,
        name: _nameC.text.trim(),
        avatar: _avatar,
        password: _passC.text,
        email: _emailC.text.trim(),
        phone: _mobileC.text.trim(),
        hidePrivateInfo: _hidePrivateInfo,
      );

      if (_avatarBytes != null) {
        try {
          final login = await AuthApi.login(
            universityId: _usernameC.text.trim(),
            password: _passC.text,
          );
          final token = login["access_token"]?.toString();
          if (token != null && token.isNotEmpty) {
            final api = ProfileApi(ApiClient.dio);
            await api.uploadAvatar(
              token: token,
              bytes: _avatarBytes,
              fileName: _avatarFileName ?? "avatar.jpg",
            );
          }
        } catch (_) {
          _showSnack(
            "\u062a\u0645 \u0627\u0644\u062a\u0633\u062c\u064a\u0644 \u0644\u0643\u0646 \u0641\u0634\u0644 \u0631\u0641\u0639 \u0627\u0644\u0635\u0648\u0631\u0629.",
            isError: true,
          );
        }
      }

      _showSnack(
        "\u062a\u0645 \u0625\u0646\u0634\u0627\u0621 \u0627\u0644\u062d\u0633\u0627\u0628 \u0628\u0646\u062c\u0627\u062d. "
        "\u064a\u0645\u0643\u0646\u0643 \u0627\u0644\u0622\u0646 \u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u062f\u062e\u0648\u0644.",
      );
      await Future.delayed(const Duration(seconds: 2));

      if (mounted) {
        Navigator.pop(context, {
          "username": _usernameC.text.trim(),
          "password": _passC.text,
        });
      }
    } on DioException catch (e) {
      final msg = _extractRegisterErrorMessageSafe(e.response?.data);
      final suggestions = _extractSuggestedUsernames(e.response?.data);
      _showSnack(msg, isError: true);
      if (suggestions.isNotEmpty) {
        await _showUsernameSuggestionsSafe(suggestions);
      }
    } catch (e) {
      _showSnack("\u062d\u062f\u062b \u062e\u0637\u0623: $e", isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /*
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final maxContentWidth = size.width.clamp(300.0, 480.0).toDouble();
    final String? nameHint = _nameHasArabic && _nameIsNotTwoPart
        ? "يفضّل كتابة الاسم بالإنجليزي وبصيغة ثنائية (الاسم الأول + اسم العائلة)"
        : _nameHasArabic
        ? "يفضّل كتابة الاسم بالإنجليزي لنتائج أفضل"
        : _nameIsNotTwoPart
        ? "يفضّل كتابة الاسم ثنائي (الاسم الأول + اسم العائلة)"
        : null;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          "حساب جديد",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxContentWidth),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: kToolbarHeight),
                                                                Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF152750,
                                        ).withAlpha(128),
                                        border: Border.all(
                                          color: Colors.white.withAlpha(26),
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  "\u0625\u062e\u0641\u0627\u0621 \u0628\u064a\u0627\u0646\u0627\u062a\u064a \u0639\u0646 \u0627\u0644\u0622\u062e\u0631\u064a\u0646",
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withAlpha(220),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  "\u0647\u064a\u0638\u0647\u0631 \u0641\u0642\u0637 \u0627\u0644\u0627\u0633\u0645 \u0648\u0627\u0644\u0628\u0627\u064a\u0648 \u0648\u0627\u0644\u0635\u0648\u0631\u0629",
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withAlpha(170),
                                                    fontSize: 12,
                                                    height: 1.3,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Switch(
                                            value: _hidePrivateInfo,
                                            onChanged: _onHidePrivateChanged,
                                            activeColor: cs.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                                  Align(
                                                    alignment:
                                                        Alignment.centerRight,
                                                    child: button,
                                                  ),
                                                ],
                                              );
                                            }

                                            return Row(
                                              children: [
                                                avatar,
                                                const SizedBox(width: 12),
                                                Expanded(child: label),
                                                button,
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF152750,
                                        ).withAlpha(128),
                                        border: Border.all(
                                          color: Colors.white.withAlpha(26),
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: LayoutBuilder(
                                        builder: (context, constraints) {
                                          final compact =
                                              constraints.maxWidth < 360;
                                          final genderLabel = Text(
                                            "الجنس",
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white.withAlpha(
                                                179,
                                              ),
                                            ),
                                          );
                                          final maleTile =
                                              RadioListTile<String>(
                                                value: "male",
                                                groupValue: _avatar,
                                                onChanged: (v) => setState(
                                                  () => _avatar = v!,
                                                ),
                                                title: const Text(
                                                  "ولد",
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                contentPadding: EdgeInsets.zero,
                                                activeColor: cs.primary,
                                              );
                                          final femaleTile =
                                              RadioListTile<String>(
                                                value: "female",
                                                groupValue: _avatar,
                                                onChanged: (v) => setState(
                                                  () => _avatar = v!,
                                                ),
                                                title: const Text(
                                                  "بنت",
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                contentPadding: EdgeInsets.zero,
                                                activeColor: cs.primary,
                                              );

                                          if (compact) {
                                            return Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                genderLabel,
                                                maleTile,
                                                femaleTile,
                                              ],
                                            );
                                          }

                                          return Row(
                                            children: [
                                              genderLabel,
                                              Expanded(child: maleTile),
                                              Expanded(child: femaleTile),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _passC,
                                      obscureText: _obscure,
                                      inputFormatters: [
                                        LengthLimitingTextInputFormatter(128),
                                      ],
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: "Password",
                                        hintStyle: TextStyle(
                                          color: Colors.white.withAlpha(179),
                                        ),
                                        prefixIcon: Icon(
                                          Icons.lock_outline,
                                          color: Colors.white.withAlpha(179),
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        filled: true,
                                        fillColor: const Color(
                                          0xFF152750,
                                        ).withAlpha(128),
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(
                                            () => _obscure = !_obscure,
                                          ),
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            color: Colors.white.withAlpha(179),
                                          ),
                                        ),
                                      ),
                                      validator:
                                          InputValidators.passwordForRegister,
                                    ),
                                    const SizedBox(height: 24),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52,
                                      child: FilledButton(
                                        onPressed: _loading ? null : _register,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: cs.primary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        child: _loading
                                            ? const SizedBox(
                                                height: 22,
                                                width: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : const Text(
                                                "إنشاء الحساب",
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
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
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  */

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final maxContentWidth = size.width.clamp(300.0, 480.0).toDouble();
    final String? nameHint = _nameHasArabic && _nameIsNotTwoPart
        ? "\u064a\u0641\u0636\u0644 \u0643\u062a\u0627\u0628\u0629 \u0627\u0644\u0627\u0633\u0645 "
            "\u0628\u0627\u0644\u0625\u0646\u062c\u0644\u064a\u0632\u064a \u0648\u0628\u0635\u064a\u063a\u0629 "
            "\u062b\u0646\u0627\u0626\u064a\u0629 (\u0627\u0644\u0627\u0633\u0645 \u0627\u0644\u0623\u0648\u0644 + "
            "\u0627\u0633\u0645 \u0627\u0644\u0639\u0627\u0626\u0644\u0629)"
        : _nameHasArabic
        ? "\u064a\u0641\u0636\u0644 \u0643\u062a\u0627\u0628\u0629 \u0627\u0644\u0627\u0633\u0645 "
            "\u0628\u0627\u0644\u0625\u0646\u062c\u0644\u064a\u0632\u064a \u0644\u0646\u062a\u0627\u0626\u062c \u0623\u0641\u0636\u0644"
        : _nameIsNotTwoPart
        ? "\u064a\u0641\u0636\u0644 \u0643\u062a\u0627\u0628\u0629 \u0627\u0644\u0627\u0633\u0645 "
            "\u062b\u0646\u0627\u0626\u064a (\u0627\u0644\u0627\u0633\u0645 \u0627\u0644\u0623\u0648\u0644 + "
            "\u0627\u0633\u0645 \u0627\u0644\u0639\u0627\u0626\u0644\u0629)"
        : null;

    InputDecoration _inputDecoration(String label, {IconData? icon}) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: colorScheme.onSurface.withAlpha(180)),
        prefixIcon: icon == null
            ? null
            : Icon(icon, color: colorScheme.onSurface.withAlpha(180)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
        ),
        filled: true,
        fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "\u062d\u0633\u0627\u0628 \u062c\u062f\u064a\u062f",
          style: TextStyle(color: colorScheme.onSurface, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: colorScheme.onSurface,
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    padding: const EdgeInsets.all(24),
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
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameC,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                InputValidators.nameCharsRegex,
                              ),
                              LengthLimitingTextInputFormatter(60),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: _inputDecoration(
                              "\u0627\u0644\u0627\u0633\u0645",
                              icon: Icons.person_outline,
                            ),
                            validator: InputValidators.fullName,
                            onChanged: _onNameChanged,
                          ),
                          if (nameHint != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              nameHint,
                              style: TextStyle(
                                color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _usernameC,
                            keyboardType: TextInputType.text,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(30),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: _inputDecoration(
                              "\u0627\u0633\u0645 \u0627\u0644\u0645\u0633\u062a\u062e\u062f\u0645",
                              icon: Icons.alternate_email,
                            ).copyWith(
                              hintText: "\u0645\u062b\u0627\u0644: ahmed_ali",
                              hintStyle:
                                  TextStyle(color: colorScheme.onSurface.withAlpha(140)),
                            ),
                            validator: InputValidators.universityId,
                            onChanged: _onUsernameChanged,
                          ),
                          if (_usernameHasArabic) ...[
                            const SizedBox(height: 8),
                            Text(
                              "\u064a\u0641\u0636\u0644 \u0627\u0633\u0645 \u0627\u0644\u0645\u0633\u062a\u062e\u062f\u0645 \u0628\u0627\u0644\u0625\u0646\u062c\u0644\u064a\u0632\u064a",
                              style: TextStyle(
                                color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _college,
                            decoration: _inputDecoration(
                              "\u0627\u0644\u0643\u0644\u064a\u0629",
                              icon: Icons.account_balance_outlined,
                            ),
                            dropdownColor: colorScheme.surface,
                            iconEnabledColor: colorScheme.onSurface,
                            style: TextStyle(color: colorScheme.onSurface),
                            items: _collegeOptionsFixed
                                .map(
                                  (college) => DropdownMenuItem<String>(
                                    value: college.value,
                                    child: Text(
                                      college.label,
                                      style:
                                          TextStyle(color: colorScheme.onSurface),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => _college = v),
                            validator: InputValidators.collegeRequired,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _emailC,
                            enabled: !_hidePrivateInfo,
                            keyboardType: TextInputType.emailAddress,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(120),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: _inputDecoration(
                              "\u0627\u0644\u0628\u0631\u064a\u062f \u0627\u0644\u0625\u0644\u0643\u062a\u0631\u0648\u0646\u064a (\u0627\u062e\u062a\u064a\u0627\u0631\u064a)",
                              icon: Icons.email_outlined,
                            ),
                            validator: InputValidators.emailOptional,
                            onChanged: (_) => _onContactFieldChanged(),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _mobileC,
                            enabled: !_hidePrivateInfo,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r"[0-9+]"),
                              ),
                              LengthLimitingTextInputFormatter(15),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: _inputDecoration(
                              "\u0631\u0642\u0645 \u0627\u0644\u0645\u0648\u0628\u0627\u064a\u0644 (\u0627\u062e\u062a\u064a\u0627\u0631\u064a)",
                              icon: Icons.phone_outlined,
                            ),
                            validator: InputValidators.phoneOptional,
                            onChanged: (_) => _onContactFieldChanged(),
                          ),
                          if (_showContactVisibilityNotice) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colorScheme.primary.withAlpha(isDark ? 40 : 20),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colorScheme.primary.withAlpha(isDark ? 95 : 45),
                                ),
                              ),
                              child: Text(
                                "\u0639\u0646\u062f \u0645\u0634\u0627\u0631\u0643\u062a\u0643 \u0641\u064a \u0623\u064a \u062c\u0631\u0648\u0628 \u062f\u0627\u062e\u0644 \u0627\u0644\u062a\u0637\u0628\u064a\u0642 "
                                "\u064a\u0638\u0647\u0631 \u0627\u0644\u0628\u0631\u064a\u062f \u0627\u0644\u0625\u0644\u0643\u062a\u0631\u0648\u0646\u064a \u0648\u0631\u0642\u0645 \u0627\u0644\u0645\u0648\u0628\u0627\u064a\u0644 "
                                "\u0627\u0644\u0630\u064a \u0623\u0636\u0641\u062a\u0647 \u0641\u064a \u0627\u0644\u062d\u0633\u0627\u0628.",
                                style: TextStyle(
                                  color: colorScheme.onSurface.withAlpha(215),
                                  fontSize: 12.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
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
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: colorScheme.surface,
                                backgroundImage: _avatarBytes != null
                                    ? MemoryImage(_avatarBytes!)
                                    : null,
                                child: _avatarBytes == null
                                    ? Icon(
                                        Icons.person_outline,
                                        size: 22,
                                        color: colorScheme.primary,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _avatarBytes == null
                                      ? "\u0625\u0636\u0627\u0641\u0629 \u0635\u0648\u0631\u0629 (\u0627\u062e\u062a\u064a\u0627\u0631\u064a)"
                                      : "\u062a\u0645 \u0627\u062e\u062a\u064a\u0627\u0631 \u0635\u0648\u0631\u0629",
                                  style: TextStyle(
                                    color: colorScheme.onSurface.withAlpha(200),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _pickAvatar,
                                icon: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 16,
                                ),
                                label:
                                    const Text("\u0627\u062e\u062a\u064a\u0627\u0631"),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colorScheme.onSurface,
                                  side: BorderSide(color: colorScheme.onSurface.withAlpha(50)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "\u0627\u0644\u062c\u0646\u0633",
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface.withAlpha(179),
                            ),
                          ),
                          RadioListTile<String>(
                            value: "male",
                            groupValue: _avatar,
                            onChanged: (v) => setState(() => _avatar = v!),
                            title: Text(
                              "\u0648\u0644\u062f",
                              style: TextStyle(color: colorScheme.onSurface),
                            ),
                            contentPadding: EdgeInsets.zero,
                            activeColor: colorScheme.primary,
                          ),
                          RadioListTile<String>(
                            value: "female",
                            groupValue: _avatar,
                            onChanged: (v) => setState(() => _avatar = v!),
                            title: Text(
                              "\u0628\u0646\u062a",
                              style: TextStyle(color: colorScheme.onSurface),
                            ),
                            contentPadding: EdgeInsets.zero,
                            activeColor: colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passC,
                            obscureText: _obscure,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(128),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: _inputDecoration(
                              "\u0643\u0644\u0645\u0629 \u0627\u0644\u0645\u0631\u0648\u0631",
                              icon: Icons.lock_outline,
                            ).copyWith(
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: colorScheme.onSurface.withAlpha(179),
                                ),
                              ),
                            ),
                            validator: InputValidators.passwordForRegister,
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: _loading ? null : _registerSafe,
                              style: FilledButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: _loading
                                  ? SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colorScheme.onPrimary,
                                      ),
                                    )
                                  : const Text(
                                      "\u0625\u0646\u0634\u0627\u0621 \u0627\u0644\u062d\u0633\u0627\u0628",
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _usernameController?.dispose();
    _nameController?.dispose();
    _passController?.dispose();
    _emailController?.dispose();
    _mobileController?.dispose();
    super.dispose();
  }
}













