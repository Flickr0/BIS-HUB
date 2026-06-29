import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/storage/token_storage.dart";
import "package:bis_alazhar/core/utils/input_validators.dart";
import "../home/home_screen.dart";
import "auth_api.dart";

class _CollegeOption {
  const _CollegeOption({required this.value, required this.label});
  final String value;
  final String label;
}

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

class OnboardingScreen extends StatefulWidget {
  final String idToken;
  final String initialName;
  final String email;

  const OnboardingScreen({
    super.key,
    required this.idToken,
    required this.initialName,
    required this.email,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _mobileController;

  bool _loading = false;
  String _avatar = "male";
  String? _college;
  bool _hidePrivateInfo = false;
  int _studyYear = 1;
  String _studyGroup = "A";

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _usernameController = TextEditingController();
    _mobileController = TextEditingController();
  }

  void _showSnack(String msg, {bool isError = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: isError ? Colors.white : colorScheme.onPrimary)),
        backgroundColor: isError ? Colors.redAccent : colorScheme.primary,
      ),
    );
  }

  Future<void> _completeRegistration() async {
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.lightImpact();
    setState(() => _loading = true);

    try {
      debugPrint("ONBOARDING: Completing registration...");
      final data = await AuthApi.registerGoogle(
        idToken: widget.idToken,
        universityId: _usernameController.text.trim(),
        college: _college!,
        studyYear: _studyYear,
        studyGroup: _studyGroup,
        name: _nameController.text.trim(),
        phone: _mobileController.text.trim(),
        hidePrivateInfo: _hidePrivateInfo,
        avatar: _avatar,
      );

      final token = data["access_token"]?.toString();
      if (token == null || token.isEmpty) {
        throw Exception("Backend token not received.");
      }

      debugPrint("ONBOARDING: Backend JWT generated and stored.");
      await TokenStorage.saveToken(token);
      await TokenStorage.saveUniversityId(_usernameController.text.trim());

      // 🆕 Save study_year & study_group from onboarding
      await TokenStorage.saveStudyYear(_studyYear);
      await TokenStorage.saveStudyGroup(_studyGroup);

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } on DioException catch (e) {
      final detail = e.response?.data?["detail"];
      final msg = detail is Map ? detail["message"] : detail?.toString();
      _showSnack(msg ?? "فشلت عملية التسجيل", isError: true);
    } catch (e) {
      _showSnack("حدث خطأ: $e", isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final maxContentWidth = size.width.clamp(300.0, 480.0).toDouble();

    InputDecoration inputDecoration(String label, {IconData? icon}) {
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
        fillColor: isDark ? colorScheme.surface : colorScheme.onSurface.withAlpha(10),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("إكمال الملف الشخصي"),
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
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.primary.withAlpha(isDark ? 0 : 30),
                          blurRadius: 40,
                          spreadRadius: 5,
                          offset: const Offset(0, -50), // ضل تحت اللوجو
                        ),
                        if (!isDark)
                          const BoxShadow(
                            color: Colors.black12,
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            "مرحباً بك! نحتاج لبعض البيانات الإضافية لإكمال حسابك.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colorScheme.onSurface.withAlpha(200),
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: _nameController,
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: inputDecoration(
                              "\u0627\u0644\u0627\u0633\u0645",
                              icon: Icons.person_outline,
                            ),
                            validator: InputValidators.fullName,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: widget.email,
                            readOnly: true,
                            enabled: false,
                            style: TextStyle(color: colorScheme.onSurface.withAlpha(150)),
                            decoration: inputDecoration(
                              "\u0627\u0644\u0628\u0631\u064a\u062f \u0627\u0644\u0625\u0644\u0643\u062a\u0631\u0648\u0646\u064a",
                              icon: Icons.email_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _usernameController,
                            keyboardType: TextInputType.text,
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: inputDecoration(
                              "\u0627\u0633\u0645 \u0627\u0644\u0645\u0633\u062a\u062e\u062f\u0645",
                              icon: Icons.alternate_email,
                            ).copyWith(
                              hintText: "\u0645\u062b\u0627\u0644: ahmed_ali",
                              hintStyle:
                                  TextStyle(color: colorScheme.onSurface.withAlpha(140)),
                            ),
                            validator: InputValidators.universityId,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _college,
                            decoration: inputDecoration(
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
                          // 🆕 الفرقة الدراسية
                          DropdownButtonFormField<int>(
                            value: _studyYear,
                            decoration: inputDecoration(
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
                                      style:
                                          TextStyle(color: colorScheme.onSurface),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => _studyYear = v!),
                            validator: (v) => v == null ? "اختر الفرقة" : null,
                          ),
                          const SizedBox(height: 12),
                          // 🆕 الشعبة (Group)
                          DropdownButtonFormField<String>(
                            value: _studyGroup,
                            decoration: inputDecoration(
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
                                      style:
                                          TextStyle(color: colorScheme.onSurface),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => _studyGroup = v!),
                            validator: (v) => v == null ? "اختر الشعبة" : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _mobileController,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r"[0-9+]"),
                              ),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: inputDecoration(
                              "\u0631\u0642\u0645 \u0627\u0644\u0645\u0648\u0628\u0627\u064a\u0644 (\u0627\u062e\u062a\u064a\u0627\u0631\u064a)",
                              icon: Icons.phone_outlined,
                            ),
                            validator: InputValidators.phoneOptional,
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _hidePrivateInfo,
                            onChanged: (v) => setState(() => _hidePrivateInfo = v),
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
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: _loading ? null : _completeRegistration,
                              style: FilledButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: _loading
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      "\u0625\u0643\u0645\u0627\u0644 \u0627\u0644\u062a\u0633\u062c\u064a\u0644",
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
    _nameController.dispose();
    _usernameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }
}
