import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

// Screens
import 'screens/login_page.dart';
import 'screens/home_page.dart';
import 'screens/upload_page.dart';
import 'screens/profile_page.dart';
import 'screens/signup_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Enable Firebase Crashlytics
    FlutterError.onError =
        FirebaseCrashlytics.instance.recordFlutterFatalError;
    FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    debugPrint("✅ Firebase & Crashlytics initialized");
  } catch (e, stack) {
    debugPrint("🔥 Firebase initialization failed: $e");
    FirebaseCrashlytics.instance.recordError(e, stack, fatal: true);
  }

  final prefs = await SharedPreferences.getInstance();
  final isDarkMode = prefs.getBool('isDarkMode') ?? false;

  runApp(MyApp(isDarkMode: isDarkMode));
}

class MyApp extends StatefulWidget {
  final bool isDarkMode;
  const MyApp({super.key, required this.isDarkMode});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late bool _isDarkMode;

  @override
  void initState() {
    super.initState();
    _isDarkMode = widget.isDarkMode;
  }

  void toggleDarkMode() async {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('isDarkMode', _isDarkMode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Potato Disease Detection',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        textTheme: GoogleFonts.poppinsTextTheme(),
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
        brightness: Brightness.light,
      ),

      darkTheme: ThemeData(
        textTheme: GoogleFonts.poppinsTextTheme(ThemeData.dark().textTheme),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        brightness: Brightness.dark,
      ),

      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,

      initialRoute: '/',

      routes: {
        '/': (context) => LoginPage(
          isDarkMode: _isDarkMode,
          toggleDarkMode: toggleDarkMode,
        ),
        '/home': (context) => HomePage(
          isDarkMode: _isDarkMode,
          toggleDarkMode: toggleDarkMode,
        ),
        '/upload': (context) => UploadPage(
          isDarkMode: _isDarkMode,
          toggleDarkMode: toggleDarkMode,
        ),
        '/profile': (context) => ProfilePage(
          isDarkMode: _isDarkMode,
          toggleDarkMode: toggleDarkMode,
        ),
        '/signup': (context) => SignupPage(
          isDarkMode: _isDarkMode,
          toggleDarkMode: toggleDarkMode,
        ),
      },
    );
  }
}
