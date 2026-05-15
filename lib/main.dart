import "package:dio/dio.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:firebase_core/firebase_core.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:hive_flutter/hive_flutter.dart";
import "package:provider/provider.dart";
import "app/theme.dart";
import "app/theme_controller.dart";
import "core/features/auth/auth_api.dart";
import "core/features/auth/login_screen.dart";
import "core/features/forum/controllers/forum_subs_controller.dart";
import "core/features/home/home_screen.dart";
import "core/features/notes/controllers/notes_controller.dart";
import "core/features/notifications/controllers/notifications_controller.dart";
import "core/features/popup_messages/controllers/popup_messages_controller.dart";
import "core/features/popup_messages/popup_message_host.dart";
import "core/features/profile/controllers/profile_controller.dart";
import "core/storage/token_storage.dart";

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await Hive.initFlutter();
  await Hive.openBox<dynamic>("schedule_cache_box");
  await Hive.openBox<dynamic>("forum_cache_box");
  await Hive.openBox<dynamic>("notifications_cache_box");
  await Hive.openBox<dynamic>("notes_cache_box");
  await Hive.openBox<dynamic>("profile_cache_box");
  
  await GoogleSignIn.instance.initialize(
    serverClientId: "163630425497-ba6ouhvsha97sla3ca9amehhm9rdrja7.apps.googleusercontent.com",
  );
  
  final themeController = ThemeController();
  await themeController.init();
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProvider(create: (_) => ForumSubsController()..preload()),
        ChangeNotifierProvider(create: (_) => NotificationsController()..preload()),
        ChangeNotifierProvider(create: (_) => PopupMessagesController()),
        ChangeNotifierProvider(create: (_) => NotesController()..preload()),
        ChangeNotifierProvider(create: (_) => ProfileController()..preload()),
      ],
      // نستخدم الـ builder هنا لضمان وجود Context جديد يرى الـ Providers
      builder: (context, child) {
        return const BISAlAzharApp();
      },
    ),
  );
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
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeController.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 500),
      themeAnimationCurve: Curves.easeInOut,
      navigatorKey: appNavigatorKey,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: TextScaler.noScaling),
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

  @override
  void initState() {
    super.initState();
    final hasLocalToken = (TokenStorage.peekToken() ?? "").isNotEmpty;
    final hasFirebaseUser = FirebaseAuth.instance.currentUser != null;
    _showHome = hasLocalToken || hasFirebaseUser;
    _validateSessionInBackground();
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
    return _showHome ? const HomeScreen() : const LoginScreen();
  }
}
