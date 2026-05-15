import "package:dio/dio.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:firebase_core/firebase_core.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/storage/token_storage.dart";
import "package:bis_alazhar/core/utils/input_validators.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:font_awesome_flutter/font_awesome_flutter.dart";
import "../home/home_screen.dart";
import "auth_api.dart";
import "onboarding_screen.dart";
import "privacy_policy_screen.dart";
import "register_screen.dart";
import "package:bis_alazhar/app/widgets/app_footer.dart";

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _loginCapPngPath = "assets/icon1.png";
  final _formKey = GlobalKey<FormState>();
  TextEditingController? _usernameController;
  TextEditingController? _passController;
  bool _loading = false;
  bool _obscure = true;

  TextEditingController get _usernameC =>
      _usernameController ??= TextEditingController();
  TextEditingController get _passC =>
      _passController ??= TextEditingController();

  @override
  void initState() {
    super.initState();
    _autoGoHomeIfLoggedIn();
  }

  Future<void> _autoGoHomeIfLoggedIn() async {
    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty || !mounted) return;

    try {
      await AuthApi.me();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (_) {
      await TokenStorage.clear();
    }
  }

  void _showSnack(String msg) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: colorScheme.onPrimary)),
        backgroundColor: colorScheme.primary,
      ),
    );
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();

    setState(() => _loading = true);
    try {
      final data = await AuthApi.login(
        universityId: _usernameC.text.trim(),
        password: _passC.text,
      );

      final token = data["access_token"]?.toString();
      if (token == null || token.isEmpty) {
        _showSnack("Login failed: token not found");
        return;
      }

      await TokenStorage.saveToken(token);
      await TokenStorage.saveUniversityId(_usernameC.text.trim());

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } on DioException catch (e) {
      final msg =
          e.response?.data?["detail"]?.toString() ??
          "Login failed. Check username/password";
      _showSnack(msg);
    } catch (e) {
      _showSnack("Error: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginWithGoogle() async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);

    try {
      debugPrint("--- GOOGLE SIGN-IN DIAGNOSTICS START ---");

      // STEP 1: Verify Firebase Initialization
      try {
        Firebase.app();
        debugPrint("STEP 1 SUCCESS: Firebase is initialized.");
      } catch (e) {
        debugPrint("STEP 1 ERROR: Firebase NOT initialized correctly: $e");
        _showSnack("Firebase not ready. Please restart the app.");
        return;
      }

      // STEP 2: Google Authentication
      debugPrint("STEP 2: Launching Google Sign-In (authenticate)...");
      final GoogleSignInAccount? googleUser = await GoogleSignIn.instance.authenticate();

      if (googleUser == null) {
        debugPrint("STEP 2 ERROR: User cancelled the Google Sign-In dialog.");
        setState(() => _loading = false);
        return;
      }
      debugPrint("STEP 3: Google account selected: ${googleUser.email}");

      // STEP 4: Retrieving Google auth tokens
      debugPrint("STEP 4: Retrieving Google auth tokens...");
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;
      debugPrint("idToken exists: ${idToken != null}");

      if (idToken == null) {
        throw Exception("Authentication failed: idToken is null.");
      }

      // STEP 5: Sign into Firebase (To satisfy AppBootstrap and Firebase-based features)
      debugPrint("STEP 5: Signing into Firebase...");
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );
      final userCredential =
          await FirebaseAuth.instance.signInWithCredential(credential);
      debugPrint("STEP 5 SUCCESS: Signed into Firebase.");

      // STEP 5.5: Get Firebase ID Token (Mandatory for backend verification)
      debugPrint("STEP 5.5: Retrieving Firebase ID Token...");
      final String? firebaseIdToken =
          await userCredential.user?.getIdToken(true);
      debugPrint("Firebase ID Token exists: ${firebaseIdToken != null}");

      if (firebaseIdToken == null) {
        throw Exception("Failed to retrieve Firebase ID Token.");
      }

      // STEP 6: Check if user exists in Backend (Sending Firebase ID Token)
      debugPrint("STEP 6: Checking backend user existence...");
      final checkResult =
          await AuthApi.checkGoogleUser(idToken: firebaseIdToken);

      if (checkResult["exists"] == true) {
        debugPrint("STEP 6 SUCCESS: User exists in backend. Logging in...");
        final backendToken = checkResult["access_token"]?.toString();
        if (backendToken != null && backendToken.isNotEmpty) {
          await TokenStorage.saveToken(backendToken);
          final user = checkResult["user"];
          if (user != null && user["university_id"] != null) {
            await TokenStorage.saveUniversityId(
              user["university_id"].toString(),
            );
          }

          debugPrint("STEP 7: Backend JWT stored. Going home.");
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
          return;
        } else {
          throw Exception("Backend token missing for existing user.");
        }
      }

      debugPrint("STEP 6: User does NOT exist in backend. Starting onboarding.");

      // STEP 7: Navigate to Onboarding
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OnboardingScreen(
            idToken: firebaseIdToken,
            initialName: googleUser.displayName ?? "",
            email: googleUser.email,
          ),
        ),
      );

    } on FirebaseAuthException catch (e, stack) {
      debugPrint("--- FIREBASE AUTH EXCEPTION ---");
      debugPrint("Code: ${e.code}");
      debugPrint("Message: ${e.message}");
      debugPrint("Stacktrace:\n$stack");
      _showSnack("Firebase Error (${e.code}): ${e.message}");
    } on PlatformException catch (e, stack) {
      debugPrint("--- PLATFORM EXCEPTION ---");
      debugPrint("Code: ${e.code}");
      debugPrint("Message: ${e.message}");
      debugPrint("Details: ${e.details}");
      debugPrint("Stacktrace:\n$stack");
      
      String displayMsg = "Sign-In Error: ${e.message}";
      if (e.code == "sign_in_failed" && e.message?.contains("28404") == true) {
        displayMsg = "Token Error [28404]: Configuration mismatch. Please clear app data.";
      }
      _showSnack(displayMsg);
    } catch (e, stack) {
      debugPrint("--- UNEXPECTED EXCEPTION ---");
      debugPrint("Error: $e");
      debugPrint("Stacktrace:\n$stack");
      _showSnack("حدث خطأ غير متوقع: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final maxContentWidth = size.width.clamp(280.0, 420.0).toDouble();
    final heroSize = (size.width * 0.58).clamp(180.0, 320.0).toDouble();

    return Scaffold(
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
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
                            Container(
                              width: heroSize,
                              height: heroSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: colorScheme.primary.withAlpha(isDark ? 0 : 40),
                                    blurRadius: 50,
                                    spreadRadius: 10,
                                  ),
                                ],
                              ),
                              child: Image.asset(
                                _loginCapPngPath,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.school_outlined,
                                  size: 64,
                                  color: colorScheme.onSurface.withAlpha(204),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: colorScheme.surface,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: colorScheme.onSurface.withAlpha(isDark ? 26 : 12),
                                ),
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
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextFormField(
                                      controller: _usernameC,
                                      keyboardType: TextInputType.text,
                                      inputFormatters: [
                                        LengthLimitingTextInputFormatter(30),
                                      ],
                                      style: TextStyle(
                                        color: colorScheme.onSurface,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: "اسم المستخدم",
                                        hintStyle: TextStyle(
                                          color: colorScheme.onSurface.withAlpha(179),
                                        ),
                                        prefixIcon: Icon(
                                          Icons.alternate_email_rounded,
                                          color: colorScheme.onSurface.withAlpha(179),
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                                        ),
                                        filled: true,
                                        fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
                                      ),
                                      validator: InputValidators.universityId,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _passC,
                                      obscureText: _obscure,
                                      style: TextStyle(
                                        color: colorScheme.onSurface,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: "كلمه المرور",
                                        hintStyle: TextStyle(
                                          color: colorScheme.onSurface.withAlpha(179),
                                        ),
                                        prefixIcon: Icon(
                                          Icons.lock_outline,
                                          color: colorScheme.onSurface.withAlpha(179),
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                                        ),
                                        filled: true,
                                        fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(
                                            () => _obscure = !_obscure,
                                          ),
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            color: colorScheme.onSurface.withAlpha(179),
                                          ),
                                        ),
                                      ),
                                      validator:
                                          InputValidators.passwordForLogin,
                                    ),
                                    const SizedBox(height: 24),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52,
                                      child: FilledButton(
                                        onPressed: _loading ? null : _login,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: colorScheme.primary,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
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
                                                "تسجيل الدخول",
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Expanded(child: Divider(color: colorScheme.onSurface.withAlpha(24))),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16),
                                          child: Text(
                                            "أو",
                                            style: TextStyle(color: colorScheme.onSurface.withAlpha(150)),
                                          ),
                                        ),
                                        Expanded(child: Divider(color: colorScheme.onSurface.withAlpha(24))),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52,
                                      child: OutlinedButton.icon(
                                        onPressed: _loading ? null : _loginWithGoogle,
                                        icon: FaIcon(
                                          FontAwesomeIcons.google,
                                          size: 20,
                                          color: colorScheme.onSurface,
                                        ),
                                        label: Text(
                                          "متابعة باستخدام جوجل",
                                          style: TextStyle(
                                            color: colorScheme.onSurface,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                            color: colorScheme.onSurface.withAlpha(50),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextButton(
                              onPressed: _loading
                                  ? null
                                  : () async {
                                      final result =
                                          await Navigator.push<
                                            Map<String, String>
                                          >(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const RegisterScreen(),
                                            ),
                                          );
                                      if (!mounted || result == null) return;
                                      final username =
                                          (result["username"] ?? "").trim();
                                      final password =
                                          (result["password"] ?? "").trim();
                                      if (username.isNotEmpty) {
                                        _usernameC.text = username;
                                      }
                                      if (password.isNotEmpty) {
                                        _passC.text = password;
                                      }
                                    },
                              child: Text(
                                "معندكش حساب؟ اعمل حساب",
                                style: TextStyle(color: colorScheme.onSurface.withAlpha(180)),
                              ),
                            ),
                            TextButton(
                              onPressed: _loading
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const PrivacyPolicyScreen(),
                                      ),
                                    ),
                              child: Text(
                                "سياسة الخصوصية",
                                style: TextStyle(
                                  color: colorScheme.onSurface.withAlpha(180),
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const AppFooter(),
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

  @override
  void dispose() {
    _usernameController?.dispose();
    _passController?.dispose();
    super.dispose();
  }
}
