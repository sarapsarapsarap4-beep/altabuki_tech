import 'package:flutter/material.dart';
import 'core/api.dart';
import 'core/session.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';

const brandNavy = Color(0xFF102A43);
const brandTeal = Color(0xFF0F9D91);
const brandGreen = Color(0xFF2E9D67);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Session.load();
  runApp(const BaqshatApp());
}

class BaqshatApp extends StatelessWidget {
  const BaqshatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'بقشات تك',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: brandTeal,
          primary: brandNavy,
          secondary: brandTeal,
          surface: const Color(0xFFF7F9FC),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: brandNavy,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          margin: const EdgeInsets.symmetric(vertical: 7),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F7FA),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Session.token == null ? const AuthScreen() : const AppShell(),
    );
  }
}
