import "dart:async";

import "package:dio/dio.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:firebase_core/firebase_core.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:hive_flutter/hive_flutter.dart";
import "package:provider/provider.dart";
import "app/theme.dart";
import "app/theme_controller.dart";
import "core/features/auth/auth_api.dart";
import "core/features/auth/login_screen.dart" deferred as login;
import "core/features/forum/controllers/forum_subs_controller.dart";
import "core/features/home/home_screen.dart" deferred as home;
import "core/features/notes/controllers/notes_controller.dart";
import "core/features/notifications/controllers/notifications_controller.dart";
import "core/features/popup_messages/controllers/popup_messages_controller.dart";
import "core/features/popup_messages/popup_message_host.dart";
import "core/features/profile/controllers/profile_controller.dart";
import "core/storage/token_storage.dart";
import "core/utils/app_responsive.dart";
import "firebase_options.dart";

import "core/utils/web_progress_stub.dart"
    if (dart.library.html) "core/utils/web_progress.dart";

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hive MUST be initialized before anything else tries to open a box.
  // Do NOT wrap in try/catch or timeout — if init fails the app cannot work.
  await Hive.initFlutter();

  setWebProgress(90);

  await Future.wait([
    _runStartupTask("Firebase", _initializeFirebase),
    _runStartupTask("GoogleSignIn", _initializeGoogleSignIn),
    _runStartupTask("Token cache", _primeTokenCache),
  ]);

  final themeController = ThemeController();
  try {
    await themeController.init();
  } catch (e) {
    debugPrint("ThemeController Initialization Error: $e");
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProvider(create: (_) => ForumSubsController()),
        ChangeNotifierProvider(create: (_) => NotificationsController()),
        ChangeNotifierProvider(create: (_) => PopupMessagesController()),
        ChangeNotifierProvider(create: (_) => NotesController()),
        ChangeNotifierProvider(create: (_) => ProfileController()),
      ],
      builder: (context, child) {
        return BISAlAzharApp();
      },
    ),
  );

  setWebProgress(100);
}

Future<void> _runStartupTask(
  String name,
  Future<void> Function() task,
) async {
  try {
    await task().timeout(const Duration(seconds: 6));
  } on TimeoutException {
    debugPrint("$name Initialization Timeout");
  } catch (e) {
    debugPrint("$name Initialization Error: $e");
  }
}

Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint("Firebase Initialization Error: $e");
  }
}

Future<void> _initializeGoogleSignIn() async {
  if (kIsWeb) return;

  try {
    await GoogleSignIn.instance.initialize(
      clientId:
          "713820712137-uslvpnig02prrur5gh35hv1cl5edqobo.apps.googleusercontent.com",
      serverClientId:
          "163630425497-ba6ouhvsha97sla3ca9amehhm9rdrja7.apps.googleusercontent.com",
    );
  } catch (e) {
    debugPrint("GoogleSignIn Initialization Error: $e");
  }
}

Future<void> _primeTokenCache() async {
  try {
    await TokenStorage.getToken();
  } catch (e) {
    debugPrint("Token Loading Error: $e");
  }
}

class BISAlAzharApp extends StatelessWidget {
  const BISAlAzharApp({super.key});

  @override
  Widget build(BuildContext context) {
    // الآن context هنا يقع تحت MultiProvider مباشرة وبإمكانه رؤية ThemeController
    final themeController = Provider.of<ThemeController>(context);

    return MaterialApp(
      title: "BIS HUB",
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(palette: themeController.palette),
      darkTheme: AppTheme.dark(palette: themeController.palette),
      themeMode: themeController.themeMode,
      themeAnimationDuration: Duration(
        milliseconds: kIsWeb ? 180 : 250,
      ),
      themeAnimationCurve: Curves.easeInOut,
      navigatorKey: appNavigatorKey,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        if (AppResponsive.shouldBlockWebLargeScreen(mediaQuery)) {
          return AppResponsive.webMobileOnlyWarning(mediaQuery);
        }

        return AppResponsive.wrapAppWithGlobalScale(
          mediaQuery: mediaQuery.copyWith(
            textScaler: AppResponsive.adaptiveTextScaler(mediaQuery),
          ),
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          child: PopupMessageHost(
            navigatorKey: appNavigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const AppBootstrap(),
    );
  }
}

class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  late bool _showHome;
  Future<void>? _homeLoadFuture;
  Future<void>? _loginLoadFuture;

  @override
  void initState() {
    super.initState();
    _homeLoadFuture = home.loadLibrary();
    _loginLoadFuture = login.loadLibrary();
    final hasLocalToken = (TokenStorage.peekToken() ?? "").isNotEmpty;
    final hasFirebaseUser = FirebaseAuth.instance.currentUser != null;
    _showHome = hasLocalToken || hasFirebaseUser;
    _validateSessionInBackground();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showHome) return;
      unawaited(context.read<ForumSubsController>().preload());
      unawaited(context.read<NotificationsController>().preload());
      unawaited(context.read<NotesController>().preload());
      unawaited(context.read<ProfileController>().preload());
    });
  }

  Future<void> _validateSessionInBackground() async {
    final token = await TokenStorage.getToken();
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if ((token == null || token.isEmpty) && firebaseUser == null) {
      if (!mounted) return;
      setState(() => _showHome = false);
      return;
    }

    if (token != null && token.isNotEmpty) {
      try {
        await AuthApi.me();
      } catch (e) {
        if (e is DioException) {
          final status = e.response?.statusCode;
          if (status == 401 || status == 403) {
            await TokenStorage.clear();
            if (firebaseUser == null) {
              if (!mounted) return;
              setState(() => _showHome = false);
            }
          }
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_showHome) {
      return FutureBuilder(
        future: _loginLoadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return login.LoginScreen();
          }
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        },
      );
    }

    return FutureBuilder(
      future: _homeLoadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return home.HomeScreen();
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
